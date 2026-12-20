// La cohorte d'une course (lib/cohorte.js), éprouvée de bout en bout sur une VRAIE base : les
// trois routes que l'app appelle (`follow`, `semaine`, `page`) passent par le vrai gestionnaire de
// api/races/[action].js. Seule l'authentification est remplacée : l'en-tête `x-banc-utilisateur`
// dit qui appelle.
//
// La base est décrite dans tests/fixtures/baseReelle.js ; sans Postgres, chaque cas est SAUTÉ.
const test = require('node:test');
const assert = require('node:assert');
const { preparer } = require('./fixtures/baseReelle');

const base = preparer(test, 'cohorte');
const { options, un, faire, litteral } = base;

let gestionnaire = null;
let cohorte = null;
if (base.disponible) {
  const authPath = require.resolve('../lib/auth');
  require.cache[authPath] = {
    id: authPath, filename: authPath, loaded: true,
    exports: { requireAuth: async (req) => req.headers['x-banc-utilisateur'] || null },
  };
  gestionnaire = require('../api/races/[action].js');
  cohorte = require('../lib/cohorte');
}

async function appeler(qui, action, { methode = 'POST', corps = null, requete = {} } = {}) {
  const req = { method: methode, headers: { 'x-banc-utilisateur': qui }, query: { action, ...requete }, body: corps };
  const reponse = { statut: 200, corps: null, headersSent: false };
  const res = {
    status(code) { reponse.statut = code; return this; },
    json(valeur) { reponse.corps = valeur; reponse.headersSent = true; this.headersSent = true; return this; },
    setHeader() {},
    headersSent: false,
  };
  await gestionnaire(req, res);
  return reponse;
}

function personne(nom) {
  return un(`INSERT INTO users (name) VALUES (${litteral(nom)}) RETURNING id`)[0].id;
}
// Un nom par course : la base refuse deux courses du même nom le même jour.
let numeroDeCourse = 0;
function course(dansJours = 60) {
  numeroDeCourse += 1;
  const nom = `marathon ${numeroDeCourse}`;
  return un(`INSERT INTO races (name, name_key, race_date) VALUES ('${nom}', '${nom}', CURRENT_DATE + ${dansJours}) RETURNING id`)[0].id;
}

// Le lundi de la semaine en cours, en UTC, comme le ferait une app réglée sur ce fuseau.
function lundiCourant(decalageEnSemaines = 0) {
  const d = new Date();
  const jour = (d.getUTCDay() + 6) % 7;
  d.setUTCDate(d.getUTCDate() - jour + 7 * decalageEnSemaines);
  return d.toISOString().slice(0, 10);
}

async function preparerLaCourse(qui, raceId, partage) {
  const r = await appeler(qui, 'follow', { corps: { raceId, sharesTraining: partage } });
  assert.equal(r.statut, 200, JSON.stringify(r.corps));
}
async function envoyer(qui, prevues, faites, lundi = lundiCourant()) {
  return appeler(qui, 'semaine', { corps: { lundi, prevues, faites } });
}
async function page(qui, raceId, lundi = lundiCourant()) {
  const r = await appeler(qui, 'page', { methode: 'GET', requete: { raceId, lundi } });
  assert.equal(r.statut, 200, JSON.stringify(r.corps));
  return r.corps;
}
const semaineDe = (p, id) => p.runners.find((c) => c.id === id)?.week;

test('une semaine partagée se lit sur la page, avec le résumé de la cohorte', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom'); const max = personne('Max');
  const raceId = course();
  await preparerLaCourse(lea, raceId, true);
  await preparerLaCourse(tom, raceId, true);
  await preparerLaCourse(max, raceId, false);
  assert.equal((await envoyer(lea, 4, 4)).corps.courses, 1);
  await envoyer(tom, 4, 2);
  const p = await page(max, raceId);
  assert.deepEqual(semaineDe(p, lea), { prevues: 4, faites: 4 });
  assert.deepEqual(semaineDe(p, tom), { prevues: 4, faites: 2 });
  assert.equal(semaineDe(p, max), null);
  assert.deepEqual(p.cohort, { total: 3, semaineConnue: 2, toutFait: 1 });
});

test('sans le partage coché, la semaine n’est même pas gardée', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom');
  const raceId = course();
  await preparerLaCourse(lea, raceId, false);
  await preparerLaCourse(tom, raceId, true);
  assert.equal((await envoyer(lea, 3, 3)).corps.courses, 0);
  assert.deepEqual(un(`SELECT semaine_du FROM race_followers WHERE user_id = '${lea}' AND semaine_du IS NOT NULL`), []);
  assert.equal(semaineDe(await page(tom, raceId), lea), null);
});

test('décocher le partage efface la semaine déjà envoyée', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom');
  const raceId = course();
  await preparerLaCourse(lea, raceId, true);
  await preparerLaCourse(tom, raceId, true);
  await envoyer(lea, 4, 3);
  assert.deepEqual(semaineDe(await page(tom, raceId), lea), { prevues: 4, faites: 3 }, 'TÉMOIN : visible avant');
  await preparerLaCourse(lea, raceId, false);
  assert.equal(semaineDe(await page(tom, raceId), lea), null);
  assert.deepEqual(un(`SELECT 1 FROM race_followers WHERE user_id = '${lea}' AND (semaine_du IS NOT NULL OR seances_prevues IS NOT NULL OR seances_faites IS NOT NULL)`), []);
});

test('changer son chrono en gardant le partage garde la semaine', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom');
  const raceId = course();
  await preparerLaCourse(lea, raceId, true);
  await envoyer(lea, 4, 3);
  await appeler(lea, 'follow', { corps: { raceId, sharesTraining: true, targetChrono: '3:30' } });
  await preparerLaCourse(tom, raceId, false);
  assert.deepEqual(semaineDe(await page(tom, raceId), lea), { prevues: 4, faites: 3 });
});

test('la semaine d’avant ne se fait pas passer pour celle-ci', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom');
  const raceId = course();
  await preparerLaCourse(lea, raceId, true);
  await preparerLaCourse(tom, raceId, false);
  // Envoyée la semaine dernière, jamais renvoyée depuis (téléphone éteint, app pas rouverte).
  faire(`UPDATE race_followers SET semaine_du = '${lundiCourant(-1)}', seances_prevues = 4, seances_faites = 4
          WHERE user_id = '${lea}'`);
  const p = await page(tom, raceId);
  assert.equal(semaineDe(p, lea), null);
  assert.deepEqual(p.cohort, { total: 2, semaineConnue: 0, toutFait: 0 });
  await envoyer(lea, 3, 1);
  assert.deepEqual(semaineDe(await page(tom, raceId), lea), { prevues: 3, faites: 1 },
                   'TÉMOIN : renvoyée cette semaine, elle reparaît');
});

test('une page demandée sans lundi s’affiche, sans semaine', options, async () => {
  const lea = personne('Léa');
  const raceId = course();
  await preparerLaCourse(lea, raceId, true);
  await envoyer(lea, 4, 1);
  const r = await appeler(lea, 'page', { methode: 'GET', requete: { raceId } });
  assert.equal(r.statut, 200);
  assert.equal(semaineDe(r.corps, lea), null);
  assert.deepEqual(r.corps.cohort, { total: 1, semaineConnue: 0, toutFait: 0 });
});

test('une course passée ne reçoit plus de semaine', options, async () => {
  const lea = personne('Léa');
  const avenir = course(30);
  await preparerLaCourse(lea, avenir, true);
  const passee = course(-3);
  faire(`INSERT INTO race_followers (race_id, user_id, shares_training) VALUES ('${passee}', '${lea}', true)`);
  assert.equal((await envoyer(lea, 3, 1)).corps.courses, 1);
  assert.deepEqual(un(`SELECT 1 FROM race_followers WHERE race_id = '${passee}' AND semaine_du IS NOT NULL`), []);
});

test('un blocage cache la semaine de la personne, pas le résumé', options, async () => {
  const lea = personne('Léa'); const tom = personne('Tom');
  const raceId = course();
  await preparerLaCourse(lea, raceId, true);
  await preparerLaCourse(tom, raceId, false);
  await envoyer(lea, 4, 4);
  faire(`INSERT INTO blocks (blocker_id, blocked_id) VALUES ('${lea}', '${tom}')`);
  const p = await page(tom, raceId);
  assert.equal(p.runners.find((c) => c.id === lea), undefined, 'la page la retirait déjà de la liste');
  assert.equal(semaineDe(p, lea), undefined);
  assert.equal(p.cohort.toutFait, 1);
});

test('ce que l’app envoie est borné', options, async () => {
  const lea = personne('Léa');
  for (const corps of [
    { lundi: lundiCourant(), prevues: 15, faites: 1 },
    { lundi: lundiCourant(), prevues: 3, faites: -1 },
    { lundi: lundiCourant(), prevues: 2.5, faites: 1 },
    { lundi: lundiCourant(-3), prevues: 3, faites: 1 },
    { lundi: '2026-02-30', prevues: 3, faites: 1 },
    { lundi: "'; DROP TABLE users; --", prevues: 3, faites: 1 },
  ]) {
    assert.equal((await appeler(lea, 'semaine', { corps })).statut, 400, JSON.stringify(corps));
  }
  const mardi = new Date(lundiCourant() + 'T00:00:00Z');
  mardi.setUTCDate(mardi.getUTCDate() + 1);
  assert.equal(cohorte.lundiValide(mardi.toISOString().slice(0, 10)), null, 'un mardi n’est pas un lundi');
  assert.equal(cohorte.lundiValide(lundiCourant()), lundiCourant(), 'TÉMOIN');
});
