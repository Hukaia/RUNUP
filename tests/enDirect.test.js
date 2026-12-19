// La course en direct et ses encouragements (lib/enDirect.js), éprouvés sur une VRAIE base.
//
// Pourquoi pas le faux `sql` des autres tests : ici tout est dans les requêtes. Qui voit qui (un
// club en commun, un suivi accepté, un blocage), la minute entre deux encouragements, l'heure de
// départ qui sert de clé, les encouragements remis une seule fois : un faux serveur qui
// reconnaîtrait des morceaux de texte répondrait « oui » à des requêtes fausses. Ce banc applique
// `db/schema.sql` à une base Postgres vide et exécute le module tel quel.
//
// Il lui faut un Postgres joignable par `psql` : `HAIZO_PG_HOTE` (hôte ou dossier de la socket)
// et `HAIZO_PG_PORT`. Sans eux, il se déclare SAUTÉ, jamais vert. La CI du serveur en démarre un
// (.github/workflows/server.yml) et exige qu'il ait tourné (`HAIZO_PG_EXIGE`).
//
// Le pont vers `psql` imite le pilote Neon sur le point qui compte : une colonne horaire revient
// en `Date` JavaScript, à la milliseconde. C'est ce qui a fait tronquer `started_at` (voir
// `demarrer`) : avec les microsecondes, l'arrivée ne retrouvait aucun encouragement.
const test = require('node:test');
const assert = require('node:assert');
const { execFileSync } = require('node:child_process');
const path = require('node:path');

const HOTE = process.env.HAIZO_PG_HOTE;
const PORT = process.env.HAIZO_PG_PORT || '5432';
const UTILISATEUR = process.env.HAIZO_PG_UTILISATEUR || 'postgres';
const BASE = 'haizo_en_direct_' + process.pid;
const disponible = Boolean(HOTE);

if (!disponible && process.env.HAIZO_PG_EXIGE) {
  throw new Error('HAIZO_PG_EXIGE est posé mais aucun Postgres n’est indiqué (HAIZO_PG_HOTE)');
}

function psql(base, args) {
  return execFileSync('psql', ['-X', '-q', '-v', 'ON_ERROR_STOP=1', '-h', HOTE, '-p', PORT, '-U', UTILISATEUR, '-d', base, ...args], {
    encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'],
  });
}

function litteral(v) {
  if (v === null || v === undefined) return 'NULL';
  if (typeof v === 'number') return String(v);
  if (typeof v === 'boolean') return v ? 'true' : 'false';
  if (v instanceof Date) return `'${v.toISOString()}'`;
  return `'${String(v).replace(/'/g, "''")}'`;
}

const HORAIRE = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d+)?([+-]\d\d:\d\d|Z)$/;
function commeNeon(ligne) {
  const sortie = {};
  for (const [cle, valeur] of Object.entries(ligne)) {
    sortie[cle] = typeof valeur === 'string' && HORAIRE.test(valeur) ? new Date(valeur) : valeur;
  }
  return sortie;
}

async function sqlReel(chaines, ...valeurs) {
  let requete = chaines[0];
  valeurs.forEach((v, i) => { requete += litteral(v) + chaines[i + 1]; });
  const renvoie = /^\s*(SELECT|WITH)/i.test(requete) || /RETURNING/i.test(requete);
  if (!renvoie) {
    psql(BASE, ['-c', requete]);
    return { rows: [] };
  }
  const sortie = psql(BASE, ['-At', '-c', `WITH t AS (${requete}) SELECT coalesce(json_agg(t), '[]') FROM t`]);
  return { rows: JSON.parse(sortie).map(commeNeon) };
}

let enDirect;
if (disponible) {
  const dbPath = require.resolve('../lib/db');
  require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: { sql: sqlReel } };
  psql('postgres', ['-c', `DROP DATABASE IF EXISTS ${BASE}`]);
  psql('postgres', ['-c', `CREATE DATABASE ${BASE}`]);
  psql(BASE, ['-f', path.join(__dirname, '..', 'db', 'schema.sql')]);
  enDirect = require('../lib/enDirect');
  test.after(() => { psql('postgres', ['-c', `DROP DATABASE IF EXISTS ${BASE}`]); });
}

const options = { skip: disponible ? false : 'aucun Postgres indiqué (HAIZO_PG_HOTE)' };

function un(requete) {
  return JSON.parse(psql(BASE, ['-At', '-c', `WITH t AS (${requete}) SELECT coalesce(json_agg(t), '[]') FROM t`]));
}
function faire(requete) { psql(BASE, ['-c', requete]); }

function personne(nom) {
  return un(`INSERT INTO users (name) VALUES (${litteral(nom)}) RETURNING id`)[0].id;
}
function club(...membres) {
  const id = un(`INSERT INTO clubs (name, invite_code) VALUES ('Club', md5(random()::text)) RETURNING id`)[0].id;
  for (const m of membres) faire(`INSERT INTO club_members (club_id, user_id) VALUES ('${id}', '${m}')`);
  return id;
}
function suit(qui, quiEstSuivi, statut = 'accepted') {
  faire(`INSERT INTO follows (follower_id, followee_id, status) VALUES ('${qui}', '${quiEstSuivi}', '${statut}')`);
}
function bloque(qui, quiEstBloque) {
  faire(`INSERT INTO blocks (blocker_id, blocked_id) VALUES ('${qui}', '${quiEstBloque}')`);
}
// Remonte les horloges d'une sortie et de ses encouragements, pour simuler le temps qui passe
// sans attendre : `secondes` dans le passé.
function vieillir(coureur, secondes) {
  faire(`UPDATE live_runs SET last_seen_at = last_seen_at - make_interval(secs => ${secondes}) WHERE user_id = '${coureur}'`);
  faire(`UPDATE live_cheers SET created_at = created_at - make_interval(secs => ${secondes}) WHERE runner_id = '${coureur}'`);
}
const noms = (liste) => liste.map((c) => c.nom).sort();

test('un membre du même club voit la coureuse et peut l’encourager', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom');
  club(lea, tom);
  await enDirect.demarrer(lea, 'run');
  await enDirect.signaler(lea, 3.456);
  const vus = await enDirect.enCeMoment(tom);
  assert.deepEqual(noms(vus), ['Léa']);
  assert.equal(vus[0].distanceKm, 3.46);
  assert.equal(vus[0].vientDEncourager, false);
  assert.equal(await enDirect.encourager(tom, lea), 'envoye');
  assert.equal((await enDirect.enCeMoment(tom))[0].vientDEncourager, true);
});

test('sans club commun ni suivi, la coureuse reste invisible et intouchable', options, async () => {
  const lea = personne('Léa'); const inconnu = personne('Inconnu');
  club(lea); club(inconnu);
  await enDirect.demarrer(lea, 'run');
  assert.deepEqual(await enDirect.enCeMoment(inconnu), []);
  assert.equal(await enDirect.encourager(inconnu, lea), 'introuvable');
});

test('un suivi accepté suffit, un suivi en attente non', options, async () => {
  const lea = personne('Léa'); const amie = personne('Amie'); const curieuse = personne('Curieuse');
  suit(amie, lea);
  suit(curieuse, lea, 'pending');
  await enDirect.demarrer(lea, 'trail');
  assert.deepEqual(noms(await enDirect.enCeMoment(amie)), ['Léa']);
  assert.deepEqual(await enDirect.enCeMoment(curieuse), []);
  assert.equal(await enDirect.encourager(curieuse, lea), 'introuvable');
});

test('le suivi compte dans un seul sens : être suivi ne fait pas voir', options, async () => {
  const lea = personne('Léa'); const fan = personne('Fan');
  suit(lea, fan);
  await enDirect.demarrer(lea, 'run');
  assert.deepEqual(await enDirect.enCeMoment(fan), []);
});

test('un blocage, dans un sens ou dans l’autre, l’emporte sur le club', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom'); const max = personne('Max');
  club(lea, tom, max);
  bloque(lea, tom);
  bloque(max, lea);
  await enDirect.demarrer(lea, 'run');
  assert.deepEqual(await enDirect.enCeMoment(tom), []);
  assert.deepEqual(await enDirect.enCeMoment(max), []);
  assert.equal(await enDirect.encourager(tom, lea), 'introuvable');
  assert.equal(await enDirect.encourager(max, lea), 'introuvable');
});

test('on ne se voit pas soi-même et on ne s’encourage pas', options, async () => {
  const lea = personne('Léa');
  club(lea);
  await enDirect.demarrer(lea, 'run');
  assert.deepEqual(await enDirect.enCeMoment(lea), []);
  assert.equal(await enDirect.encourager(lea, lea), 'introuvable');
});

test('trois minutes sans signal : la sortie n’est plus en cours', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom');
  club(lea, tom);
  await enDirect.demarrer(lea, 'run');
  vieillir(lea, enDirect.VIVANT_SECONDES - 10);
  assert.equal((await enDirect.enCeMoment(tom)).length, 1, 'TÉMOIN : encore vivante juste avant la limite');
  vieillir(lea, 20);
  assert.deepEqual(await enDirect.enCeMoment(tom), []);
  assert.equal(await enDirect.encourager(tom, lea), 'introuvable');
  // Un signal la fait revivre : un tunnel n'est pas une arrivée.
  await enDirect.signaler(lea, 5);
  assert.equal((await enDirect.enCeMoment(tom)).length, 1);
});

test('une minute entre deux encouragements de la même personne', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom'); const max = personne('Max');
  club(lea, tom, max);
  await enDirect.demarrer(lea, 'run');
  assert.equal(await enDirect.encourager(tom, lea), 'envoye');
  assert.equal(await enDirect.encourager(tom, lea), 'trop_tot');
  assert.equal(await enDirect.encourager(max, lea), 'envoye', 'TÉMOIN : la minute est par paire, pas par coureuse');
  vieillir(lea, enDirect.ENTRE_DEUX_SECONDES + 1);
  await enDirect.signaler(lea, 1);
  assert.equal(await enDirect.encourager(tom, lea), 'envoye');
});

test('le signal remet chaque encouragement une fois, dans l’ordre', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom'); const max = personne('Max');
  club(lea, tom, max);
  await enDirect.demarrer(lea, 'run');
  await enDirect.encourager(tom, lea);
  await enDirect.encourager(max, lea);
  const premier = await enDirect.signaler(lea, 1.2);
  assert.equal(premier.enCours, true);
  assert.deepEqual(premier.encouragements.map((e) => e.nom), ['Tom', 'Max']);
  const second = await enDirect.signaler(lea, 1.4);
  assert.deepEqual(second.encouragements, []);
});

test('l’arrivée rend une ligne par personne, puis efface tout', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom'); const max = personne('Max');
  club(lea, tom, max);
  await enDirect.demarrer(lea, 'run');
  await enDirect.encourager(tom, lea);
  vieillir(lea, enDirect.ENTRE_DEUX_SECONDES + 1);
  await enDirect.signaler(lea, 2);
  await enDirect.encourager(tom, lea);
  await enDirect.encourager(max, lea);
  const fin = await enDirect.terminer(lea);
  assert.deepEqual(fin.encouragements, [{ nom: 'Tom', fois: 2 }, { nom: 'Max', fois: 1 }]);
  assert.deepEqual(un(`SELECT 1 FROM live_runs WHERE user_id = '${lea}'`), []);
  assert.deepEqual(un(`SELECT 1 FROM live_cheers WHERE runner_id = '${lea}'`), []);
  assert.deepEqual(await enDirect.enCeMoment(tom), []);
  assert.deepEqual((await enDirect.signaler(lea, 3)), { enCours: false, encouragements: [] });
});

test('un nouveau départ efface les encouragements de la sortie d’avant', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom');
  club(lea, tom);
  await enDirect.demarrer(lea, 'run');
  await enDirect.encourager(tom, lea);
  await enDirect.demarrer(lea, 'run');
  // Pas seulement ignorés : effacés. Le serveur ne garde rien d'une course finie.
  assert.deepEqual(un(`SELECT 1 FROM live_cheers WHERE runner_id = '${lea}'`), []);
  assert.deepEqual((await enDirect.signaler(lea, 0.5)).encouragements, []);
  assert.deepEqual((await enDirect.terminer(lea)).encouragements, []);
});

test('un blocage posé après l’encouragement le fait taire', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom');
  club(lea, tom);
  await enDirect.demarrer(lea, 'run');
  await enDirect.encourager(tom, lea);
  bloque(lea, tom);
  assert.deepEqual((await enDirect.signaler(lea, 1)).encouragements, []);
  assert.deepEqual((await enDirect.terminer(lea)).encouragements, []);
});

test('les valeurs reçues de l’app sont bornées', options, async () => {
  assert.equal(enDirect.distanceValide('abc'), 0);
  assert.equal(enDirect.distanceValide(-3), 0);
  assert.equal(enDirect.distanceValide(1e9), 9999.99);
  assert.equal(enDirect.disciplineValide('parachute'), 'run');
  assert.equal(enDirect.disciplineValide('bike'), 'bike');
  const lea = personne('Léa'); const tom = personne('Tom');
  club(lea, tom);
  await enDirect.demarrer(lea, "'; DROP TABLE users; --");
  assert.equal((await enDirect.enCeMoment(tom))[0].discipline, 'run');
});
