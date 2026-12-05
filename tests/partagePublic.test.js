// Ce qu'une page publique montre (chantier 10 du check-up) : une liste blanche, vérifiée champ
// par champ, pour qu'aucune colonne ne s'y retrouve par accident.
const test = require('node:test');
const assert = require('node:assert');
const { carteDInvitation, carteDeSortie, annonceDeDossard } = require('../lib/partagePublic');

const personne = {
  id: '1b2c3d4e-0000-4000-8000-000000000001', name: 'Léa', last_name: 'Martin', username: 'lea',
  email: 'lea@exemple.fr', avatar_url: 'https://blob.exemple/avatar.jpg', avatar_data: 'AAAA', is_private: false,
};

test("l'invitation ne montre que le prénom et la photo", () => {
  assert.deepStrictEqual(carteDInvitation(personne), { prenom: 'Léa', photo: 'https://blob.exemple/avatar.jpg' });
  assert.deepStrictEqual(carteDInvitation({ ...personne, avatar_url: null }), { prenom: 'Léa', photo: null });
  assert.strictEqual(carteDInvitation({ ...personne, name: '  ' }), null);
});

const sortie = {
  ...personne, type: 'run', distance_km: '10.237', duration_seconds: 3121.6, avg_pace: '5:05',
  title: 'Sortie du dimanche', discipline: 'run', created_at: new Date('2027-01-17T08:30:00Z'),
  route_preview: [[48.85, 2.35]], avg_heart_rate: 152, kcal: 640, note: 'genou un peu raide', photo_url: 'https://x/p.jpg',
};

test('une sortie partagée montre ses chiffres et rien de plus', () => {
  const carte = carteDeSortie(sortie);
  assert.deepStrictEqual(carte, {
    prenom: 'Léa', distanceKm: 10.2, dureeSecondes: 3122, allure: '5:05',
    titre: 'Sortie du dimanche', discipline: 'run', jour: '2027-01-17',
  });
  const texte = JSON.stringify(carte);
  for (const interdit of ['48.85', '152', '640', 'genou', 'p.jpg', 'Martin', 'lea@', 'AAAA']) {
    assert.ok(!texte.includes(interdit), `« ${interdit} » ne doit pas sortir`);
  }
});

test("un profil privé, ou autre chose qu'une course, ne montre rien", () => {
  assert.strictEqual(carteDeSortie({ ...sortie, is_private: true }), null);
  assert.strictEqual(carteDeSortie({ ...sortie, type: 'badge' }), null);
  assert.strictEqual(carteDeSortie(null), null);
});

test('une allure mal formée ou un titre vide disparaissent au lieu de passer', () => {
  const carte = carteDeSortie({ ...sortie, avg_pace: '<script>', title: '   ' });
  assert.strictEqual(carte.allure, null);
  assert.strictEqual(carte.titre, null);
});

test("une annonce de dossard dit la course et qui la publie, sans plus", () => {
  const annonce = annonceDeDossard({
    id: 'p1', kind: 'bib_offer', text: 'Je cède mon dossard', created_at: new Date('2027-01-10T10:00:00Z'),
    race_id: 'r1', race_name: 'Semi de Paris', city: 'Paris', race_date: '2027-03-07', distance_km: '21.1',
    author_id: 'u1', author_name: 'Léa', avatar_url: null, email: 'lea@exemple.fr',
  });
  assert.strictEqual(annonce.race.distanceKm, 21.1);
  assert.strictEqual(annonce.author.name, 'Léa');
  assert.ok(!JSON.stringify(annonce).includes('lea@'));
});
