#!/usr/bin/env node
// Les bancs sur vraie base rougissent-ils quand on casse le code exprès ?
//
// Cinq bancs : la course en direct (tests/enDirect.test.js, lib/enDirect.js), la cohorte d'une
// course (tests/cohorte.test.js, lib/cohorte.js et api/races/[action].js), l'envoi sur Strava
// (tests/stravaPartage.test.js, lib/stravaPartage.js, face à un faux Strava strict, sans base), et
// les outils du coach (tests/outilsDuCoach.test.js, lib/outilsDuCoach.js et api/coach.js), et
// l'ouverture de la connexion à Strava (tests/stravaOuverture.test.js, api/strava/[action].js). Chaque mutation retire
// une garde d'un fichier et déclare le test qui DOIT rougir. Un banc qui reste vert devant une
// garde retirée ne protège rien : c'est ce que ce script débusque. Le TÉMOIN de chaque banc
// (aucune mutation) doit, lui, rester entièrement vert.
//
// Il lui faut le même Postgres que le banc (HAIZO_PG_HOTE, HAIZO_PG_PORT). Le fichier d'origine
// est remis en place quoi qu'il arrive.
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const RACINE = path.join(__dirname, '..');
const EN_DIRECT = { fichier: path.join(RACINE, 'lib', 'enDirect.js'), banc: path.join(RACINE, 'tests', 'enDirect.test.js') };
const COHORTE = { fichier: path.join(RACINE, 'lib', 'cohorte.js'), banc: path.join(RACINE, 'tests', 'cohorte.test.js') };
const COURSES = { fichier: path.join(RACINE, 'api', 'races', '[action].js'), banc: COHORTE.banc };
const STRAVA = { fichier: path.join(RACINE, 'lib', 'stravaPartage.js'), banc: path.join(RACINE, 'tests', 'stravaPartage.test.js') };
const OUTILS = { fichier: path.join(RACINE, 'lib', 'outilsDuCoach.js'), banc: path.join(RACINE, 'tests', 'outilsDuCoach.test.js') };
const COACH = { fichier: path.join(RACINE, 'api', 'coach.js'), banc: OUTILS.banc };
const OUVERTURE = { fichier: path.join(RACINE, 'api', 'strava', '[action].js'), banc: path.join(RACINE, 'tests', 'stravaOuverture.test.js') };
const DECONNEXION = { fichier: OUVERTURE.fichier, banc: path.join(RACINE, 'tests', 'stravaDeconnexion.test.js') };
const REVOCATION = { fichier: path.join(RACINE, 'lib', 'strava.js'), banc: DECONNEXION.banc };

if (!process.env.HAIZO_PG_HOTE) {
  console.error('mutations_des_bancs : aucun Postgres indiqué (HAIZO_PG_HOTE), rien n’a été éprouvé.');
  process.exit(1);
}

const MUTATIONS = [
  // ─── La course en direct ───
  {
    ...EN_DIRECT,
    nom: 'heure de départ aux microsecondes',
    avant: "date_trunc('milliseconds', now())", apres: 'now()',
    rougit: 'l’arrivée rend une ligne par personne',
  },
  {
    ...EN_DIRECT,
    nom: 'blocage oublié dans la liste',
    avant: "WHERE (b.blocker_id = ${lecteur} AND b.blocked_id = l.user_id)\n             OR (b.blocker_id = l.user_id AND b.blocked_id = ${lecteur}))",
    apres: 'WHERE false)',
    rougit: 'un blocage, dans un sens ou dans l’autre',
  },
  {
    ...EN_DIRECT,
    nom: 'suivi en attente compté comme accepté',
    avant: "f.followee_id = l.user_id AND f.status = 'accepted'", apres: 'f.followee_id = l.user_id',
    rougit: 'un suivi accepté suffit',
  },
  {
    ...EN_DIRECT,
    nom: 'suivi lu dans le mauvais sens',
    avant: 'f.follower_id = ${lecteur} AND f.followee_id = l.user_id', apres: 'f.followee_id = ${lecteur} AND f.follower_id = l.user_id',
    rougit: 'le suivi compte dans un seul sens',
  },
  {
    ...EN_DIRECT,
    nom: 'club : la présence du coureur n’est plus vérifiée',
    avant: 'JOIN club_members p ON p.club_id = v.club_id\n            WHERE v.user_id = ${lecteur} AND p.user_id = l.user_id)',
    apres: 'JOIN club_members p ON p.club_id = v.club_id\n            WHERE v.user_id = ${lecteur})',
    rougit: 'sans club commun ni suivi',
  },
  {
    ...EN_DIRECT,
    nom: 'encouragement remis à chaque signal',
    avant: 'AND c.delivered_at IS NULL', apres: '',
    rougit: 'le signal remet chaque encouragement une fois',
  },
  {
    ...EN_DIRECT,
    nom: 'sortie éteinte jamais considérée comme finie',
    avant: 'AND l.last_seen_at > now() - make_interval(secs => ${VIVANT_SECONDES})', apres: '',
    rougit: 'trois minutes sans signal',
  },
  {
    ...EN_DIRECT,
    nom: 'plus de minute entre deux encouragements',
    avant: "if (recent.length > 0) return 'trop_tot';", apres: '',
    rougit: 'une minute entre deux encouragements',
  },
  {
    ...EN_DIRECT,
    nom: 'on peut s’encourager soi-même',
    avant: 'if (lecteur === coureur) return null;', apres: '',
    rougit: 'on ne se voit pas soi-même',
  },
  {
    ...EN_DIRECT,
    nom: 'le nouveau départ garde les vieux encouragements',
    avant: 'await sql`DELETE FROM live_cheers WHERE runner_id = ${userId}`;\n  const { rows } = await sql`\n    INSERT',
    apres: 'const { rows } = await sql`\n    INSERT',
    rougit: 'un nouveau départ efface',
  },
  // ─── La cohorte ───
  {
    ...COHORTE, nom: 'semaine gardée sans le partage coché',
    avant: '       AND f.shares_training\n       AND r.race_date >= CURRENT_DATE', apres: '       AND r.race_date >= CURRENT_DATE',
    rougit: 'sans le partage coché',
  },
  {
    ...COHORTE, nom: 'semaine posée sur une course passée',
    avant: '       AND r.race_date >= CURRENT_DATE\n', apres: '\n',
    rougit: 'une course passée',
  },
  {
    ...COHORTE, nom: 'la semaine d’avant montrée comme celle-ci',
    avant: '         AND f.semaine_du = ${lundi}::date\n', apres: '\n',
    rougit: 'la semaine d’avant',
  },
  {
    ...COHORTE, nom: '« tout fait » sans regarder les séances faites',
    avant: '\n                              AND seances_faites >= seances_prevues)', apres: ')',
    rougit: 'une semaine partagée se lit sur la page',
  },
  {
    ...COHORTE, nom: 'un mardi accepté comme lundi',
    avant: 'if (date.getUTCDay() !== 1) return null;', apres: '',
    rougit: 'ce que l’app envoie est borné',
  },
  {
    ...COHORTE, nom: 'plus de borne sur le nombre de séances',
    avant: 'valeur >= 0 && valeur <= SEANCES_MAX', apres: 'true',
    rougit: 'ce que l’app envoie est borné',
  },
  {
    ...COURSES, nom: 'décocher le partage garde la semaine',
    avant: 'semaine_du = CASE WHEN EXCLUDED.shares_training THEN race_followers.semaine_du END',
    apres: 'semaine_du = race_followers.semaine_du',
    rougit: 'décocher le partage efface',
  },
  {
    // La semaine d'une personne bloquée n'est retirée que par la liste de la page : c'est donc
    // cette garde-là qui doit rougir (voir l'en-tête de `semaineDeLaCohorte`).
    ...COURSES, nom: 'la page montre quelqu’un qui m’a bloqué',
    avant: '      AND u.id NOT IN (SELECT blocker_id FROM blocks WHERE blocked_id = ${userId})\n    ORDER BY\n      -- Celles et ceux',
    apres: '    ORDER BY\n      -- Celles et ceux',
    rougit: 'un blocage cache la semaine',
  },
  // ─── L'envoi sur Strava ───
  {
    ...STRAVA, nom: 'une activité déjà là est ignorée, on crée un doublon',
    avant: '  if (existante) {', apres: '  if (false) {',
    rougit: 'déjà sur Strava',
  },
  {
    ...STRAVA, nom: 'n’importe quelle activité dans la demi-heure est « la même »',
    avant: '    .filter((a) => a.ecart <= ECART_TOLERE_SECONDES)\n', apres: '',
    rougit: 'une activité d’un autre sport',
  },
  {
    ...STRAVA, nom: 'le sport n’est plus comparé',
    avant: '    .filter((a) => memeFamille(sport, a))\n', apres: '',
    rougit: 'une activité d’un autre sport',
  },
  {
    ...STRAVA, nom: 'la description se répète à chaque envoi',
    avant: '  if (actuelle.includes(description)) return;', apres: '',
    rougit: 'renvoyer la même sortie',
  },
  {
    ...STRAVA, nom: 'un doublon signalé au suivi n’est plus complété',
    avant: "    const doublon = doublonDe(corps?.error);\n    if (doublon) {\n      await ajouterLaDescription(requete, jeton, doublon, description);\n      return { activiteId: doublon, mode: 'completee' };\n    }\n    if (corps?.error)",
    apres: '    if (corps?.error)',
    rougit: 'un fichier jugé en double',
  },
  {
    ...STRAVA, nom: 'un fichier refusé passe pour « en cours »',
    avant: "    if (corps?.error) throw new ErreurStrava('strava_fichier_refuse', 422);", apres: '',
    rougit: 'un fichier refusé pour une autre raison',
  },
  {
    ...STRAVA, nom: 'un GPX même sans heures',
    avant: '  if (sortie.gpx) {', apres: '  if (true) {',
    rougit: 'sans heures, une activité manuelle',
  },
  {
    ...STRAVA, nom: 'une pause de trop après le dernier suivi',
    avant: '    if (essai < ESSAIS_DE_SUIVI - 1) await attendre(PAUSE_DE_SUIVI_MS);', apres: '    await attendre(PAUSE_DE_SUIVI_MS);',
    rougit: 'encore en traitement après quatre suivis',
  },
  // ─── Les outils du coach, versionnés ───
  {
    ...OUTILS, nom: 'une app sans version reçoit les outils qu’elle ne sait pas appliquer',
    avant: '  if (Number.isInteger(version) && version >= 2) return OUTILS_V2;', apres: '  return OUTILS_V2;',
    rougit: 'sans version, une app déjà publiée',
  },
  {
    ...OUTILS, nom: 'une version en chaîne de caractères est crue',
    avant: 'Number.isInteger(version) && version >= 2', apres: 'Number(version) >= 2',
    rougit: 'ce qui n\'est pas un entier connu',
  },
  {
    ...COACH, nom: 'le point d’entrée ignore la version annoncée',
    avant: 'body.tools = outilsDuCoach(versionDesOutils);', apres: 'body.tools = outilsDuCoach(2);',
    rougit: 'le point d\'entrée joint la liste',
  },
  {
    ...COACH, nom: 'les outils partent même sans allow_actions',
    avant: '  if (allowActions === true) {', apres: '  if (true) {',
    rougit: 'TÉMOIN : sans allow_actions',
  },
  // ─── La connexion à Strava, fermée tant que Strava n'a pas validé Haizo ───
  {
    ...OUVERTURE, nom: 'la connexion est toujours ouverte',
    avant: "  return env.STRAVA_OUVERT === '1';", apres: '  return true;',
    rougit: 'sans STRAVA_OUVERT, la connexion est fermée',
  },
  {
    ...OUVERTURE, nom: 'n’importe quelle valeur ouvre la connexion',
    avant: "  return env.STRAVA_OUVERT === '1';", apres: '  return Boolean(env.STRAVA_OUVERT);',
    rougit: 'toute autre valeur la laisse fermée',
  },
  {
    ...DECONNEXION, nom: 'la déconnexion ne révoque plus rien chez Strava',
    avant: '    if (jeton) await revoquer(jeton);', apres: '',
    rougit: 'se déconnecter révoque le jeton',
  },
  {
    ...DECONNEXION, nom: 'une panne de Strava empêche la déconnexion',
    avant: "  } catch (e) {\n    console.error('strava deauthorize:', e.message);\n  }\n",
    apres: "  } finally {}\n",
    rougit: 'Strava injoignable',
  },
  {
    ...REVOCATION, nom: 'la révocation part en GET',
    avant: "  const res = await fetch(DEAUTHORIZE_URL, {\n    method: 'POST',", apres: "  const res = await fetch(DEAUTHORIZE_URL, {\n    method: 'GET',",
    rougit: 'se déconnecter révoque le jeton',
  },
];

function jouer(banc) {
  const r = spawnSync(process.execPath, ['--test', banc], { encoding: 'utf8', env: process.env });
  const rouges = [...r.stdout.matchAll(/^not ok \d+ - (.*)$/gm)].map((m) => m[1]);
  const sautes = /# skipped [1-9]/.test(r.stdout);
  return { rouges, sautes, sortie: r.stdout };
}

const fichiers = [...new Set(MUTATIONS.map((m) => m.fichier))];
const originaux = new Map(fichiers.map((f) => [f, fs.readFileSync(f, 'utf8')]));
const remettre = () => { for (const [f, texte] of originaux) fs.writeFileSync(f, texte); };
let echecs = 0;
try {
  for (const banc of new Set(MUTATIONS.map((m) => m.banc))) {
    const temoin = jouer(banc);
    if (temoin.rouges.length || temoin.sautes) {
      console.error(`TÉMOIN rouge ou sauté (${path.basename(banc)}) :`, temoin.rouges, temoin.sortie.slice(-800));
      process.exit(1);
    }
    console.log(`TÉMOIN vert : ${path.basename(banc)}`);
  }
  for (const m of MUTATIONS) {
    const original = originaux.get(m.fichier);
    // UNE SEULE OCCURRENCE : un texte présent deux fois muterait peut-être une autre requête que
    // celle qu'on croit (c'est arrivé : le filtre des blocages existe trois fois dans api/races).
    const occurrences = original.split(m.avant).length - 1;
    if (occurrences !== 1) {
      console.error(`✗ ${m.nom} : le texte à muter apparaît ${occurrences} fois, la mutation ne prouve rien`);
      echecs++;
      continue;
    }
    fs.writeFileSync(m.fichier, original.replace(m.avant, m.apres));
    const { rouges } = jouer(m.banc);
    if (rouges.some((t) => t.startsWith(m.rougit))) {
      console.log(`✓ ${m.nom} → rouge : ${m.rougit}…`);
    } else {
      console.error(`✗ ${m.nom} : « ${m.rougit}… » est resté vert (rouges : ${JSON.stringify(rouges)})`);
      echecs++;
    }
    fs.writeFileSync(m.fichier, original);
  }
} finally {
  remettre();
}
if (echecs) process.exit(1);
console.log(`${MUTATIONS.length} mutations, toutes vues.`);
