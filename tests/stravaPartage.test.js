// L'envoi d'une sortie sur Strava (lib/stravaPartage.js), face à un FAUX STRAVA STRICT : il ne
// connaît que les requêtes de l'API qu'on lui décrit, vérifie leur méthode et leurs paramètres, et
// répond 400 à tout le reste. Un décor qui dirait « oui » à une requête qu'il ne comprend pas
// laisserait passer un envoi mal formé.
const test = require('node:test');
const assert = require('node:assert');
const { partager, suivre, sortieValide, ErreurStrava, doublonDe } = require('../lib/stravaPartage');

const API = 'https://www.strava.com/api/v3';
const DEBUT = '2026-12-20T09:15:00Z';
const T = Date.parse(DEBUT) / 1000;

function fauxStrava({ activites = [], descriptions = {}, suivis = [], envoi = { id: 77 }, statutForce = null } = {}) {
  const journal = [];
  const etat = { descriptions: { ...descriptions }, suivis: [...suivis] };
  async function requete(url, options = {}) {
    const methode = options.method || 'GET';
    journal.push({ methode, url, corps: options.body, entetes: options.headers || {} });
    const reponse = (statut, corps) => ({ status: statut, ok: statut >= 200 && statut < 300, json: async () => corps });
    if (statutForce) return reponse(statutForce, { message: 'refusé' });
    if (options.headers?.authorization !== 'Bearer jeton') return reponse(401, {});
    const u = new URL(url);
    const chemin = u.pathname.replace('/api/v3', '');
    if (methode === 'GET' && chemin === '/athlete/activities') {
      const apres = Number(u.searchParams.get('after'));
      const avant = Number(u.searchParams.get('before'));
      if (!Number.isFinite(apres) || !Number.isFinite(avant)) return reponse(400, {});
      return reponse(200, activites.filter((a) => {
        const t = Date.parse(a.start_date) / 1000;
        return t > apres && t < avant;
      }));
    }
    const activite = /^\/activities\/(\d+)$/.exec(chemin);
    if (activite && methode === 'GET') {
      const id = Number(activite[1]);
      if (!(id in etat.descriptions)) return reponse(404, {});
      return reponse(200, { id, description: etat.descriptions[id] });
    }
    if (activite && methode === 'PUT') {
      const id = Number(activite[1]);
      if (!(id in etat.descriptions)) return reponse(404, {});
      const corps = JSON.parse(options.body);
      if (typeof corps.description !== 'string' || Object.keys(corps).length !== 1) return reponse(400, {});
      etat.descriptions[id] = corps.description;
      return reponse(200, { id });
    }
    if (methode === 'POST' && chemin === '/uploads') {
      const f = options.body;
      if (!(f instanceof FormData) || f.get('data_type') !== 'gpx' || !f.get('file') || !f.get('external_id')) return reponse(400, {});
      return reponse(201, envoi);
    }
    const suivi = /^\/uploads\/(\d+)$/.exec(chemin);
    if (suivi && methode === 'GET') {
      return reponse(200, etat.suivis.length ? etat.suivis.shift() : { status: 'Your activity is still being processed.' });
    }
    if (methode === 'POST' && chemin === '/activities') {
      const f = new URLSearchParams(options.body);
      for (const cle of ['name', 'sport_type', 'start_date_local', 'elapsed_time']) if (!f.get(cle)) return reponse(400, {});
      return reponse(201, { id: 555 });
    }
    return reponse(400, { message: `requête inconnue : ${methode} ${chemin}` });
  }
  return { requete, journal, etat };
}

const sortie = (plus = {}) => ({
  nom: 'Footing tranquille', description: 'Séance du plan Haizo · semaine tenue', sport: 'Run',
  debut: DEBUT, debutLocal: '2026-12-20T10:15:00', dureeSecondes: 2400, distanceMetres: 7200,
  idExterne: 'haizo-1797761700', gpx: null, ...plus,
});
const sansAttente = async () => {};
const GPX = '<?xml version="1.0"?><gpx version="1.1"><trk><trkseg><trkpt lat="48.8" lon="2.3"><time>2026-12-20T09:15:00Z</time></trkpt></trkseg></trk></gpx>';

test('déjà sur Strava (montre synchronisée) : on complète la description, on ne crée rien', async () => {
  const s = fauxStrava({
    activites: [{ id: 42, sport_type: 'Run', start_date: '2026-12-20T09:17:00Z' }],
    descriptions: { 42: 'Matin froid' },
  });
  const r = await partager({ jeton: 'jeton', sortie: sortie({ gpx: GPX }), requete: s.requete, attendre: sansAttente });
  assert.deepEqual(r, { activiteId: 42, mode: 'completee' });
  assert.equal(s.etat.descriptions[42], 'Matin froid\n\nSéance du plan Haizo · semaine tenue');
  assert.equal(s.journal.some((j) => j.url.endsWith('/uploads')), false, 'aucun envoi de fichier');
});

test('renvoyer la même sortie ne répète pas la description', async () => {
  const s = fauxStrava({
    activites: [{ id: 42, sport_type: 'TrailRun', start_date: DEBUT }],
    descriptions: { 42: 'Séance du plan Haizo · semaine tenue' },
  });
  await partager({ jeton: 'jeton', sortie: sortie(), requete: s.requete, attendre: sansAttente });
  assert.equal(s.journal.some((j) => j.methode === 'PUT'), false);
});

test('une activité d’un autre sport, ou partie vingt minutes plus tôt, n’est pas la même sortie', async () => {
  const s = fauxStrava({
    activites: [
      { id: 1, sport_type: 'Ride', start_date: DEBUT },
      { id: 2, sport_type: 'Run', start_date: '2026-12-20T08:55:00Z' },
    ],
    descriptions: { 1: '', 2: '' },
  });
  const r = await partager({ jeton: 'jeton', sortie: sortie(), requete: s.requete, attendre: sansAttente });
  assert.deepEqual(r, { activiteId: 555, mode: 'manuelle' });
  assert.equal(s.etat.descriptions[1], '', 'TÉMOIN : le vélo n’a pas été touché');
  assert.equal(s.etat.descriptions[2], '');
});

test('un tracé horodaté part en fichier GPX, avec son sport et son identifiant', async () => {
  const s = fauxStrava({ suivis: [{ status: 'Your activity is still being processed.' }, { activity_id: 9001 }] });
  let pauses = 0;
  const r = await partager({ jeton: 'jeton', sortie: sortie({ gpx: GPX, sport: 'TrailRun' }), requete: s.requete,
                             attendre: async () => { pauses += 1; } });
  assert.deepEqual(r, { activiteId: 9001, mode: 'gps' });
  assert.equal(pauses, 1);
  const envoi = s.journal.find((j) => j.url === `${API}/uploads`);
  assert.equal(envoi.corps.get('sport_type'), 'TrailRun');
  assert.equal(envoi.corps.get('external_id'), 'haizo-1797761700');
  assert.equal(envoi.corps.get('description'), 'Séance du plan Haizo · semaine tenue');
});

test('un fichier jugé en double par Strava complète l’activité existante', async () => {
  const s = fauxStrava({
    suivis: [{ error: 'haizo-1797761700.gpx duplicate of activity 31337', activity_id: null }],
    descriptions: { 31337: '' },
  });
  const r = await partager({ jeton: 'jeton', sortie: sortie({ gpx: GPX }), requete: s.requete, attendre: sansAttente });
  assert.deepEqual(r, { activiteId: 31337, mode: 'completee' });
  assert.equal(s.etat.descriptions[31337], 'Séance du plan Haizo · semaine tenue');
});

test('encore en traitement après quatre suivis : on rend la main avec l’identifiant de l’envoi', async () => {
  const s = fauxStrava();
  let pauses = 0;
  const r = await partager({ jeton: 'jeton', sortie: sortie({ gpx: GPX }), requete: s.requete,
                             attendre: async () => { pauses += 1; } });
  assert.deepEqual(r, { uploadId: 77, mode: 'enCours' });
  assert.equal(pauses, 3, 'pas de pause après le dernier essai');
  // Le suivi repris plus tard aboutit.
  s.etat.suivis.push({ activity_id: 9002 });
  assert.deepEqual(await suivre(s.requete, 'jeton', 77, 'x', { attendre: sansAttente }), { activiteId: 9002, mode: 'gps' });
});

test('un fichier refusé pour une autre raison qu’un doublon est une erreur, pas un succès', async () => {
  const s = fauxStrava({ suivis: [{ error: 'Time information is missing from file.' }] });
  await assert.rejects(partager({ jeton: 'jeton', sortie: sortie({ gpx: GPX }), requete: s.requete, attendre: sansAttente }),
                       (e) => e instanceof ErreurStrava && e.code === 'strava_fichier_refuse');
});

test('sans heures, une activité manuelle : durée et distance, jamais un GPX inventé', async () => {
  const s = fauxStrava();
  const r = await partager({ jeton: 'jeton', sortie: sortie(), requete: s.requete, attendre: sansAttente });
  assert.deepEqual(r, { activiteId: 555, mode: 'manuelle' });
  const envoi = new URLSearchParams(s.journal.find((j) => j.url === `${API}/activities` && j.methode === 'POST').corps);
  assert.equal(envoi.get('start_date_local'), '2026-12-20T10:15:00');
  assert.equal(envoi.get('elapsed_time'), '2400');
  assert.equal(envoi.get('distance'), '7200');
});

test('un accès révoqué chez Strava remonte comme tel', async () => {
  const s = fauxStrava({ statutForce: 401 });
  await assert.rejects(partager({ jeton: 'jeton', sortie: sortie(), requete: s.requete, attendre: sansAttente }),
                       (e) => e instanceof ErreurStrava && e.statut === 401);
});

test('ce que l’app envoie est vérifié avant tout appel', () => {
  assert.ok(sortieValide(sortie()), 'TÉMOIN');
  assert.equal(sortieValide(sortie({ idExterne: 'a b' })), null);
  assert.equal(sortieValide(sortie({ debutLocal: '20/12/2026 10:15' })), null);
  assert.equal(sortieValide(sortie({ dureeSecondes: 0 })), null);
  assert.equal(sortieValide(sortie({ gpx: 'pas un gpx' })), null);
  assert.equal(sortieValide(sortie({ nom: '  ' })), null);
  assert.equal(sortieValide(sortie({ sport: 'Parachute' })).sport, 'Run');
});

test('le numéro de l’activité en double se lit dans le message de Strava', () => {
  assert.equal(doublonDe('Test_Walk.gpx duplicate of activity 21234316'), 21234316);
  assert.equal(doublonDe('duplicate of 99'), 99);
  assert.equal(doublonDe('Time information is missing from file.'), null);
});
