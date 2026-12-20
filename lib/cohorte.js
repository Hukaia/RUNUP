// LA COHORTE D'UNE COURSE (chantiers Ladder, 20 décembre 2026).
//
// Tous ceux qui préparent la même course forment une cohorte. La page de la course la montrait
// déjà en liste (« Qui la prépare ») ; la cohorte y ajoute la SEMAINE EN COURS : combien de
// séances chacun avait prévues, combien il en a faites. C'est la mesure juste d'une préparation
// commune : quelqu'un qui prépare son premier 10 km n'a pas à se comparer en kilomètres à un
// marathonien, mais « 3 sur 4 » se lit pareil pour les deux.
//
// # Qui montre quoi
//
// Rien sans `race_followers.shares_training`, la case « Montrer où j'en suis de ma préparation »
// de la page, déjà fausse par défaut. Le serveur n'ENREGISTRE la semaine que pour les courses où
// elle est cochée (une donnée qu'on ne montre pas n'a pas à être gardée), et l'efface quand on la
// décoche.
//
// # De quelle semaine parle-t-on
//
// L'app envoie son lundi, dans SON fuseau ; la page reçoit celui de la lectrice. Une semaine n'est
// montrée que si c'est la même : celle de la semaine dernière, jamais renvoyée depuis, ne se fait
// pas passer pour celle d'aujourd'hui.
const { sql } = require('./db');

const SEANCES_MAX = 14;
const JOUR_MS = 24 * 60 * 60 * 1000;

function compteValide(valeur) {
  return Number.isInteger(valeur) && valeur >= 0 && valeur <= SEANCES_MAX ? valeur : null;
}

// « 2026-12-14 » : un vrai lundi, à une semaine au plus d'aujourd'hui (les fuseaux et un
// téléphone resté hors ligne le dimanche soir tiennent dans cette marge). Sinon null.
function lundiValide(texte, maintenant = new Date()) {
  if (typeof texte !== 'string' || !/^\d{4}-\d\d-\d\d$/.test(texte)) return null;
  const date = new Date(texte + 'T00:00:00Z');
  if (Number.isNaN(date.getTime()) || date.toISOString().slice(0, 10) !== texte) return null;
  if (date.getUTCDay() !== 1) return null;
  const ecart = Math.abs(date.getTime() - maintenant.getTime());
  return ecart <= 8 * JOUR_MS ? texte : null;
}

// La semaine de quelqu'un, posée sur chaque course à venir où il partage sa préparation. Rend le
// nombre de courses touchées (0 quand il ne partage nulle part : rien n'est gardé).
async function enregistrerLaSemaine(userId, { lundi, prevues, faites }) {
  const { rows } = await sql`
    UPDATE race_followers f
       SET semaine_du = ${lundi}::date, seances_prevues = ${prevues}, seances_faites = ${faites}
      FROM races r
     WHERE r.id = f.race_id
       AND f.user_id = ${userId}
       AND f.shares_training
       AND r.race_date >= CURRENT_DATE
    RETURNING f.race_id
  `;
  return rows.length;
}

// Les semaines d'une course pour la semaine `lundi`, par personne, et le résumé de la cohorte.
//
// Le blocage n'est PAS refait ici : la page n'affiche une semaine que sur la ligne d'une personne
// de sa liste « Qui la prépare », et cette liste retire déjà les personnes bloquées dans un sens
// ou dans l'autre (api/races/[action].js, `handlePage`). Le résumé les compte, puisqu'il ne nomme
// personne. Le banc le vérifie par la page entière.
async function semaineDeLaCohorte(raceId, lundi) {
  const { rows: resume } = await sql`
    SELECT COUNT(*)::int AS total,
           COUNT(*) FILTER (WHERE shares_training AND semaine_du = ${lundi}::date AND seances_prevues > 0)::int AS connues,
           COUNT(*) FILTER (WHERE shares_training AND semaine_du = ${lundi}::date AND seances_prevues > 0
                              AND seances_faites >= seances_prevues)::int AS tout_fait
      FROM race_followers
     WHERE race_id = ${raceId}
  `;
  const parPersonne = new Map();
  if (lundi) {
    const { rows } = await sql`
      SELECT f.user_id, f.seances_prevues, f.seances_faites
        FROM race_followers f
       WHERE f.race_id = ${raceId}
         AND f.shares_training
         AND f.semaine_du = ${lundi}::date
         AND f.seances_prevues IS NOT NULL
    `;
    for (const r of rows) parPersonne.set(r.user_id, { prevues: r.seances_prevues, faites: r.seances_faites });
  }
  const r = resume[0] || { total: 0, connues: 0, tout_fait: 0 };
  return {
    resume: { total: r.total, semaineConnue: lundi ? r.connues : 0, toutFait: lundi ? r.tout_fait : 0 },
    parPersonne,
  };
}

module.exports = { SEANCES_MAX, compteValide, lundiValide, enregistrerLaSemaine, semaineDeLaCohorte };
