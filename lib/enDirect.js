// LA COURSE EN DIRECT ET SES ENCOURAGEMENTS (chantiers Ladder, 19 décembre 2026).
//
// Quelqu'un qui a allumé « Montrer quand je cours » (réglage de l'app, éteint par défaut) annonce
// son départ, puis signale toutes les minutes qu'il court encore. Les gens de ses clubs et ceux
// qui le suivent le voient en haut de la Communauté ; un toucher lui envoie un encouragement, que
// la voix lui dit à la minute suivante. À l'arrivée, l'app reçoit la liste complète pour l'écran
// de fin, et le serveur efface tout.
//
// # Ce que le serveur ne sait pas, et c'est voulu
//
// Ni position, ni tracé, ni allure : une heure de départ, une distance, une discipline. Le direct
// dit « Léa court, 6,2 km », jamais où.
//
// # Qui voit qui
//
// La même règle que pour les sorties (`canViewActivity` dans lib/social.js), mise en une seule
// requête parce que la liste porte sur plusieurs coureurs à la fois :
//
//   · un blocage, dans un sens ou dans l'autre, l'emporte sur tout ;
//   · sinon, partager AUJOURD'HUI un club (les deux y sont encore) suffit ;
//   · sinon, suivre la personne, suivi accepté (un compte privé ne se voit donc qu'ainsi).
//
// # Une sortie qui ne finit pas proprement
//
// Batterie, app tuée, réseau perdu : la fin n'arrive jamais. La ligne cesse d'être « en cours »
// trois minutes après le dernier signal (`VIVANT_SECONDES`), et le départ suivant la remplace.
const { sql } = require('./db');
const { isBlockedEitherWay } = require('./social');

// Trois signaux manqués d'affilée : au-delà, on ne prétend plus que la personne court.
const VIVANT_SECONDES = 180;
// Un encouragement par minute et par paire. La voix le dit à la minute suivante : plus serré, on
// fabrique une file que la coureuse entendrait pendant dix minutes.
const ENTRE_DEUX_SECONDES = 60;
const PLAFOND_PAR_JOUR = 200;
const DISCIPLINES = ['run', 'trail', 'bike', 'swim'];
const PLUS_LONGUE_LISTE = 20;

function distanceValide(valeur) {
  const n = Number(valeur);
  if (!Number.isFinite(n) || n < 0) return 0;
  return Math.min(Math.round(n * 100) / 100, 9999.99);
}

function disciplineValide(valeur) {
  return DISCIPLINES.includes(valeur) ? valeur : 'run';
}

// Le départ. L'heure est tronquée à la milliseconde, et ce n'est pas un détail : elle sert de clé
// à chaque encouragement (`run_started_at`), le pilote Neon la rend en `Date` JavaScript (à la
// milliseconde), et l'app la renvoie telle quelle. Avec les microsecondes de `now()`, la jointure
// de l'arrivée comparerait une heure exacte à une heure arrondie, et ne trouverait personne.
//
// Remplace une sortie précédente restée ouverte, et ses encouragements avec : ils
// appartenaient à une autre course.
async function demarrer(userId, discipline) {
  await sql`DELETE FROM live_cheers WHERE runner_id = ${userId}`;
  const { rows } = await sql`
    INSERT INTO live_runs (user_id, started_at, last_seen_at, distance_km, discipline)
    VALUES (${userId}, date_trunc('milliseconds', now()), now(), 0, ${disciplineValide(discipline)})
    ON CONFLICT (user_id) DO UPDATE
      SET started_at = EXCLUDED.started_at, last_seen_at = now(), distance_km = 0, discipline = EXCLUDED.discipline
    RETURNING started_at
  `;
  return { enCours: true, depuis: rows[0].started_at };
}

// Le signal de la minute. Rend les encouragements pas encore dits, et les marque dits dans la même
// instruction : deux signaux qui se croisent ne peuvent pas les rendre deux fois.
//
// `enCours: false` quand la ligne n'existe plus (fin déjà reçue, compte supprimé) : l'app cesse
// alors de signaler au lieu d'insister toutes les minutes pour rien.
async function signaler(userId, distanceKm) {
  const { rows } = await sql`
    UPDATE live_runs SET last_seen_at = now(), distance_km = ${distanceValide(distanceKm)}
     WHERE user_id = ${userId}
    RETURNING started_at
  `;
  if (!rows[0]) return { enCours: false, encouragements: [] };
  const { rows: remis } = await sql`
    UPDATE live_cheers c SET delivered_at = now()
      FROM users u
     WHERE u.id = c.from_user_id
       AND c.runner_id = ${userId}
       AND c.run_started_at = ${rows[0].started_at}
       AND c.delivered_at IS NULL
       AND NOT EXISTS (
         SELECT 1 FROM blocks b
          WHERE (b.blocker_id = ${userId} AND b.blocked_id = c.from_user_id)
             OR (b.blocker_id = c.from_user_id AND b.blocked_id = ${userId}))
    RETURNING c.id, u.name, c.created_at
  `;
  remis.sort((a, b) => new Date(a.created_at) - new Date(b.created_at));
  return {
    enCours: true,
    encouragements: remis.map((r) => ({ id: r.id, nom: r.name, le: r.created_at })),
  };
}

// L'arrivée. Rend qui a encouragé, une ligne par personne dans l'ordre de son premier
// encouragement, puis efface la sortie et tout ce qui s'y rattache.
async function terminer(userId) {
  const { rows } = await sql`
    SELECT u.name, count(*)::int AS fois, min(c.created_at) AS premier
      FROM live_cheers c
      JOIN live_runs l ON l.user_id = c.runner_id AND l.started_at = c.run_started_at
      JOIN users u ON u.id = c.from_user_id
     WHERE c.runner_id = ${userId}
       AND NOT EXISTS (
         SELECT 1 FROM blocks b
          WHERE (b.blocker_id = ${userId} AND b.blocked_id = c.from_user_id)
             OR (b.blocker_id = c.from_user_id AND b.blocked_id = ${userId}))
     GROUP BY c.from_user_id, u.name
     ORDER BY premier
  `;
  await sql`DELETE FROM live_cheers WHERE runner_id = ${userId}`;
  await sql`DELETE FROM live_runs WHERE user_id = ${userId}`;
  return { encouragements: rows.map((r) => ({ nom: r.name, fois: r.fois })) };
}

// Ceux que `lecteur` peut voir courir en ce moment. La règle complète est dans l'en-tête.
async function enCeMoment(lecteur) {
  const { rows } = await sql`
    SELECT l.user_id, u.name, u.avatar_url, l.started_at, l.distance_km, l.discipline,
           EXISTS (
             SELECT 1 FROM live_cheers c
              WHERE c.runner_id = l.user_id AND c.from_user_id = ${lecteur}
                AND c.run_started_at = l.started_at
                AND c.created_at > now() - make_interval(secs => ${ENTRE_DEUX_SECONDES})
           ) AS vient_d_encourager
      FROM live_runs l
      JOIN users u ON u.id = l.user_id
     WHERE l.user_id <> ${lecteur}
       AND l.last_seen_at > now() - make_interval(secs => ${VIVANT_SECONDES})
       AND NOT EXISTS (
         SELECT 1 FROM blocks b
          WHERE (b.blocker_id = ${lecteur} AND b.blocked_id = l.user_id)
             OR (b.blocker_id = l.user_id AND b.blocked_id = ${lecteur}))
       AND (
         EXISTS (
           SELECT 1 FROM club_members v
             JOIN club_members p ON p.club_id = v.club_id
            WHERE v.user_id = ${lecteur} AND p.user_id = l.user_id)
         OR EXISTS (
           SELECT 1 FROM follows f
            WHERE f.follower_id = ${lecteur} AND f.followee_id = l.user_id AND f.status = 'accepted'))
     ORDER BY l.started_at DESC
     LIMIT ${PLUS_LONGUE_LISTE}
  `;
  return rows.map((r) => ({
    userId: r.user_id,
    nom: r.name,
    avatarUrl: r.avatar_url || null,
    depuis: r.started_at,
    distanceKm: Number(r.distance_km),
    discipline: r.discipline,
    vientDEncourager: r.vient_d_encourager === true,
  }));
}

// Peut-on encourager `coureur` en ce moment ? La même règle que la liste, coureur par coureur :
// une sortie vivante, aucun blocage, un club en commun ou un suivi accepté.
async function peutEncourager(lecteur, coureur) {
  if (lecteur === coureur) return null;
  const { rows } = await sql`
    SELECT started_at FROM live_runs
     WHERE user_id = ${coureur}
       AND last_seen_at > now() - make_interval(secs => ${VIVANT_SECONDES})
  `;
  if (!rows[0]) return null;
  if (await isBlockedEitherWay(lecteur, coureur)) return null;
  const { rows: club } = await sql`
    SELECT 1 FROM club_members v JOIN club_members p ON p.club_id = v.club_id
     WHERE v.user_id = ${lecteur} AND p.user_id = ${coureur} LIMIT 1
  `;
  if (club.length === 0) {
    const { rows: suivi } = await sql`
      SELECT 1 FROM follows
       WHERE follower_id = ${lecteur} AND followee_id = ${coureur} AND status = 'accepted'
    `;
    if (suivi.length === 0) return null;
  }
  return rows[0].started_at;
}

// Envoyer un encouragement. Renvoie un état que le gestionnaire traduit en code HTTP :
// `introuvable` ne distingue volontairement pas « ne court pas » de « pas le droit de le voir »,
// pour ne pas apprendre à un inconnu qui court en ce moment.
async function encourager(lecteur, coureur) {
  const depuis = await peutEncourager(lecteur, coureur);
  if (!depuis) return 'introuvable';
  const { rows: recent } = await sql`
    SELECT 1 FROM live_cheers
     WHERE runner_id = ${coureur} AND from_user_id = ${lecteur}
       AND run_started_at = ${depuis}
       AND created_at > now() - make_interval(secs => ${ENTRE_DEUX_SECONDES})
     LIMIT 1
  `;
  if (recent.length > 0) return 'trop_tot';
  await sql`
    INSERT INTO live_cheers (runner_id, from_user_id, run_started_at)
    VALUES (${coureur}, ${lecteur}, ${depuis})
  `;
  return 'envoye';
}

module.exports = {
  VIVANT_SECONDES, ENTRE_DEUX_SECONDES, PLAFOND_PAR_JOUR, DISCIPLINES,
  distanceValide, disciplineValide,
  demarrer, signaler, terminer, enCeMoment, peutEncourager, encourager,
};
