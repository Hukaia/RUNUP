// « Se déconnecter » révoque l'accès chez Strava, et pas seulement chez nous (21 décembre 2026).
// Sans révocation, Haizo restait autorisée chez Strava et la personne comptait toujours dans la
// limite de dix comptes d'une app non validée.
const test = require('node:test');
const assert = require('node:assert');

// Un faux `sql` qui ne connaît que les deux requêtes de la déconnexion, et refuse le reste.
let connexion = null;
let effacements = 0;
const dbPath = require.resolve('../lib/db');
require.cache[dbPath] = {
  id: dbPath, filename: dbPath, loaded: true,
  exports: {
    sql: async (morceaux) => {
      const requete = morceaux.join('?');
      if (requete.includes('SELECT access_token, refresh_token, expires_at FROM strava_connections')) {
        return { rows: connexion ? [connexion] : [] };
      }
      if (requete.includes('DELETE FROM strava_connections WHERE user_id')) {
        effacements++;
        connexion = null;
        return { rows: [] };
      }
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

// Un faux Strava strict : seule la révocation, en POST et avec un jeton, répond 200.
let revocations = [];
let stravaEnPanne = false;
global.fetch = async (url, options = {}) => {
  if (stravaEnPanne) throw new Error('réseau coupé');
  const jeton = (options.headers?.authorization || '').replace('Bearer ', '');
  if (url === 'https://www.strava.com/oauth/deauthorize' && options.method === 'POST' && jeton) {
    revocations.push(jeton);
    return { ok: true, status: 200, json: async () => ({ access_token: jeton }) };
  }
  return { ok: false, status: 400, json: async () => ({ message: 'requête inattendue' }) };
};

async function deconnecter() {
  let code = null;
  const res = { status(s) { code = s; return this; }, setHeader() { return this; }, json() { return this; } };
  await handler({ method: 'POST', query: { action: 'disconnect' }, headers: {} }, res);
  return code;
}

const VALIDE = () => ({
  access_token: 'jeton-valide', refresh_token: 'r', expires_at: new Date(Date.now() + 3600_000).toISOString(),
});

test('se déconnecter révoque le jeton chez Strava, puis efface la connexion', async () => {
  connexion = VALIDE(); revocations = []; effacements = 0; stravaEnPanne = false;
  assert.strictEqual(await deconnecter(), 200);
  assert.deepStrictEqual(revocations, ['jeton-valide']);
  assert.strictEqual(effacements, 1);
});

test('Strava injoignable : la déconnexion se fait quand même chez nous', async () => {
  connexion = VALIDE(); revocations = []; effacements = 0; stravaEnPanne = true;
  assert.strictEqual(await deconnecter(), 200);
  assert.strictEqual(effacements, 1);
  stravaEnPanne = false;
});

test('TÉMOIN : sans connexion, rien à révoquer, et la réponse reste 200', async () => {
  connexion = null; revocations = []; effacements = 0;
  assert.strictEqual(await deconnecter(), 200);
  assert.deepStrictEqual(revocations, []);
  assert.strictEqual(effacements, 1);
});
