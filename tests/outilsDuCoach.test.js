// Les outils du coach, versionnés (21 décembre 2026). « Je fais une sortie longue de 50 min
// aujourd'hui » : le coach répondait « ça marche » sans aucun outil pour le faire, et la séance
// guidée restait le fractionné du plan. Deux outils de plus, que seule une app qui sait les
// appliquer reçoit : une app plus ancienne verrait le coach annoncer un changement qu'elle ne
// sait pas faire, c'est-à-dire la même panne.
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');

const { outilsDuCoach, OUTILS_V1, OUTILS_V2, VERSION_LA_PLUS_RECENTE } = require('../lib/outilsDuCoach');

const noms = (outils) => outils.map((o) => o.name);
const V1 = ['ease_training_load', 'set_sensitive_area', 'set_running_days', 'move_todays_session', 'resume_normal_training'];

test('sans version, une app déjà publiée reçoit exactement ses cinq outils', () => {
  assert.deepStrictEqual(noms(outilsDuCoach(undefined)), V1);
  assert.deepStrictEqual(noms(outilsDuCoach(1)), V1);
  assert.strictEqual(outilsDuCoach(undefined), OUTILS_V1);
});

test('ce qui n\'est pas un entier connu retombe sur la liste 1', () => {
  for (const v of [null, '2', 0, -3, 1.5, {}, []]) {
    assert.deepStrictEqual(noms(outilsDuCoach(v)), V1, `version ${JSON.stringify(v)}`);
  }
});

test('la version 2 ajoute remplacer et échanger la séance du jour', () => {
  assert.deepStrictEqual(noms(outilsDuCoach(2)), [...V1, 'replace_todays_session', 'swap_todays_session']);
  // Une version future reçoit ce que ce serveur connaît de plus récent, pas la liste 1.
  assert.strictEqual(outilsDuCoach(7), OUTILS_V2);
});

test('la version 2 oriente l\'allègement vers les nouveaux outils, la version 1 reste intacte', () => {
  const allegerV1 = OUTILS_V1.find((o) => o.name === 'ease_training_load').description;
  const allegerV2 = OUTILS_V2.find((o) => o.name === 'ease_training_load').description;
  assert.ok(!allegerV1.includes('replace_todays_session'));
  assert.ok(allegerV2.includes('replace_todays_session'), 'le remplacement du texte a raté : la phrase source a changé');
});

test('les schémas des nouveaux outils exigent leur unique champ', () => {
  const remplacer = OUTILS_V2.find((o) => o.name === 'replace_todays_session');
  const echanger = OUTILS_V2.find((o) => o.name === 'swap_todays_session');
  assert.deepStrictEqual(remplacer.input_schema.required, ['minutes']);
  assert.deepStrictEqual(echanger.input_schema.required, ['with_day']);
});

// GARDE SUR LE TEXTE SOURCE, déclarée comme telle : Swift ne tourne pas ici. L'app annonce sa
// version dans `CoachService.versionDesOutils` ; si elle dépassait celle du serveur, elle
// croirait avoir des outils qui n'arrivent pas, et si le serveur montait sans elle, rien ne le
// dirait. Les deux nombres doivent être égaux.
test('garde sur le texte source : la version de l\'app est celle du serveur', () => {
  const source = fs.readFileSync(path.join(__dirname, '..', 'Haizo', 'Services', 'CoachService.swift'), 'utf8');
  const m = source.match(/static let versionDesOutils = (\d+)/);
  assert.ok(m, 'versionDesOutils introuvable dans CoachService.swift');
  assert.strictEqual(Number(m[1]), VERSION_LA_PLUS_RECENTE);
});

// LE POINT D'ENTRÉE LUI-MÊME, avec un faux `sql` qui ne sait répondre qu'au compteur
// d'utilisation et refuse tout le reste, et un faux Anthropic qui garde ce qu'on lui envoie.
const dbPath = require.resolve('../lib/db');
require.cache[dbPath] = {
  id: dbPath, filename: dbPath, loaded: true,
  exports: {
    sql: async (morceaux) => {
      const requete = morceaux.join('?');
      if (requete.includes('coach_usage')) return { rows: [{ count: 1 }] };
      throw new Error(`requête inattendue : ${requete}`);
    },
  },
};
const authPath = require.resolve('../lib/auth');
require.cache[authPath] = {
  id: authPath, filename: authPath, loaded: true,
  exports: { requireAuth: async () => null },
};
process.env.RUNUP_APP_SECRET = 'secret-de-test';
process.env.ANTHROPIC_API_KEY = 'cle-de-test';
const handler = require('../api/coach');

async function appeler(corps) {
  let envoye = null;
  const fetchAvant = global.fetch;
  global.fetch = async (url, options) => {
    if (url !== 'https://api.anthropic.com/v1/messages') {
      return { status: 400, text: async () => '{"error":"adresse inattendue"}' };
    }
    envoye = JSON.parse(options.body);
    return { status: 200, text: async () => '{"content":[]}' };
  };
  const res = {
    statut: null,
    status(s) { this.statut = s; return this; },
    setHeader() { return this; },
    json() { return this; },
    send() { return this; },
  };
  try {
    await handler({ method: 'POST', headers: { 'x-haizo-secret': 'secret-de-test' }, body: corps }, res);
  } finally {
    global.fetch = fetchAvant;
  }
  return { statut: res.statut, envoye };
}

const BASE = { system: 'Tu es un coach.', messages: [{ role: 'user', content: 'Je fais 50 min en EF.' }] };

test('le point d\'entrée joint la liste de la version annoncée', async () => {
  const v2 = await appeler({ ...BASE, allow_actions: true, actions_version: 2 });
  assert.strictEqual(v2.statut, 200);
  assert.deepStrictEqual(noms(v2.envoye.tools), [...V1, 'replace_todays_session', 'swap_todays_session']);

  const ancienne = await appeler({ ...BASE, allow_actions: true });
  assert.deepStrictEqual(noms(ancienne.envoye.tools), V1);
});

test('TÉMOIN : sans allow_actions, aucun outil, quelle que soit la version', async () => {
  const r = await appeler({ ...BASE, actions_version: 2 });
  assert.strictEqual(r.statut, 200);
  assert.strictEqual(r.envoye.tools, undefined);
});
