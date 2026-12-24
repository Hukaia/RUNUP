// La connexion à Strava, fermée tant que Strava n'a pas validé Haizo (21 décembre 2026). Un
// examinateur d'Apple qui toucherait « Connect with Strava » tomberait sur la page d'erreur de
// Strava (dix comptes au plus) : l'app ne montre le bouton que si `open` est vrai.
const test = require('node:test');
const assert = require('node:assert');

// Un faux `sql` qui ne sait lire que la connexion Strava de la personne, et refuse le reste.
let connexion = null;
const dbPath = require.resolve('../lib/db');
require.cache[dbPath] = {
  id: dbPath, filename: dbPath, loaded: true,
  exports: {
    sql: async (morceaux) => {
      const requete = morceaux.join('?');
      if (requete.includes('FROM strava_connections WHERE user_id')) return { rows: connexion ? [connexion] : [] };
      throw new Error(`requête inattendue : ${requete}`);
    },
  },
};
const authPath = require.resolve('../lib/auth');
require.cache[authPath] = {
  id: authPath, filename: authPath, loaded: true,
  exports: { requireAuth: async () => 'u-1' },
};
const handler = require('../api/strava/[action]');

async function statut() {
  let corps = null;
  let code = null;
  const res = {
    status(s) { code = s; return this; },
    setHeader() { return this; },
    json(c) { corps = c; return this; },
  };
  await handler({ method: 'GET', query: { action: 'status' }, headers: {} }, res);
  return { code, corps };
}

test('sans STRAVA_OUVERT, la connexion est fermée', async () => {
  delete process.env.STRAVA_OUVERT;
  connexion = null;
  const { code, corps } = await statut();
  assert.strictEqual(code, 200);
  assert.strictEqual(corps.open, false);
  assert.strictEqual(corps.connected, false);
});

test('STRAVA_OUVERT=1 ouvre la connexion', async () => {
  process.env.STRAVA_OUVERT = '1';
  const { corps } = await statut();
  assert.strictEqual(corps.open, true);
});

test('toute autre valeur la laisse fermée', async () => {
  for (const v of ['true', 'oui', '0', '', ' 1']) {
    process.env.STRAVA_OUVERT = v;
    const { corps } = await statut();
    assert.strictEqual(corps.open, false, `STRAVA_OUVERT=${JSON.stringify(v)}`);
  }
});

test('TÉMOIN : fermée, une personne déjà connectée garde sa connexion et son envoi', async () => {
  delete process.env.STRAVA_OUVERT;
  connexion = { connected_at: '2026-12-20T20:00:00.000Z', scopes: 'read,activity:read_all,activity:write' };
  const { corps } = await statut();
  assert.strictEqual(corps.open, false);
  assert.strictEqual(corps.connected, true);
  assert.strictEqual(corps.canShare, true);
});
