// La course en direct et ses encouragements (lib/enDirect.js), éprouvés sur une VRAIE base.
//
// Pourquoi pas le faux `sql` des autres tests : ici tout est dans les requêtes. Qui voit qui (un
// club en commun, un suivi accepté, un blocage), la minute entre deux encouragements, l'heure de
// départ qui sert de clé, les encouragements remis une seule fois : un faux serveur qui
// reconnaîtrait des morceaux de texte répondrait « oui » à des requêtes fausses. Ce banc applique
// `db/schema.sql` à une base Postgres vide et exécute le module tel quel.
//
// La base, et ce qu'il faut pour qu'elle existe, sont décrites dans tests/fixtures/baseReelle.js.
// Son pont vers `psql` rend les heures en `Date` à la milliseconde, comme le pilote Neon : c'est
// ce qui a fait tronquer `started_at` (voir `demarrer`) ; avec les microsecondes, l'arrivée ne
// retrouvait aucun encouragement.
const test = require('node:test');
const assert = require('node:assert');
const { preparer } = require('./fixtures/baseReelle');

const base = preparer(test, 'en_direct');
const { options, un, faire, litteral } = base;
const enDirect = base.disponible ? require('../lib/enDirect') : null;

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
