// Qui peut parler au coach (chantier 9 du check-up). La preuve est la transaction d'abonnement
// signée par Apple ; ces tests signent avec la chaîne FABRIQUÉE de `chaine_apple_test.json`, la
// même que ceux des notifications d'abonnement.
const test = require('node:test');
const assert = require('node:assert');
const crypto = require('crypto');

const { decider, verifierLaPreuve, avecSocle, SOCLE } = require('../lib/accesAuCoach');
const { IDENTIFIANT_DE_L_APP } = require('../lib/notificationsApple');
const chaine = require('./fixtures/chaine_apple_test.json');

const OPTIONS = { racine: chaine.empreinteRacine };
const cle = crypto.createPrivateKey(chaine.cleDeLaFeuille);
const MAINTENANT = Date.parse('2027-01-20T10:00:00.000Z');

function signer(contenu) {
  const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const enTete = b64({ alg: 'ES256', x5c: [chaine.feuille, chaine.intermediaire, chaine.racine] });
  const corps = b64(contenu);
  const signature = crypto.sign('sha256', Buffer.from(`${enTete}.${corps}`), { key: cle, dsaEncoding: 'ieee-p1363' });
  return `${enTete}.${corps}.${signature.toString('base64url')}`;
}

function preuve(champs = {}) {
  return signer({
    bundleId: IDENTIFIANT_DE_L_APP,
    productId: 'com.hicsuntco.runup.plus.yearly',
    originalTransactionId: '2000000812345678',
    expiresDate: Date.parse('2027-02-15T10:00:00.000Z'),
    signedDate: Date.parse('2027-01-15T10:00:00.000Z'),
    ...champs,
  });
}

const avec = (p, exiger = true) => decider({ preuve: p, exiger, ...OPTIONS, maintenant: MAINTENANT });

test('un abonnement en cours ouvre le coach, et donne la clé du plafond', () => {
  const d = avec(preuve());
  assert.strictEqual(d.acces, true);
  assert.strictEqual(d.motif, 'abonnement');
  assert.strictEqual(d.cle, `a:${crypto.createHash('sha256').update('2000000812345678').digest('hex')}`);
  assert.ok(!d.cle.includes('2000000812345678'), 'le numéro de transaction ne sert jamais tel quel');
});

test('expiré, révoqué, autre produit ou autre app : refusé', () => {
  assert.strictEqual(avec(preuve({ expiresDate: MAINTENANT - 1 })).motif, 'preuve_expire');
  assert.strictEqual(avec(preuve({ revocationDate: MAINTENANT - 1 })).motif, 'preuve_revoque');
  assert.strictEqual(avec(preuve({ productId: 'com.autre.produit' })).motif, 'preuve_autre_produit');
  assert.strictEqual(avec(preuve({ bundleId: 'com.exemple.autre' })).motif, 'preuve_autre_app');
});

test('une preuve modifiée après signature est refusée', () => {
  const [enTete, , signature] = preuve().split('.');
  const truque = Buffer.from(JSON.stringify({ bundleId: IDENTIFIANT_DE_L_APP, productId: 'com.hicsuntco.runup.plus.yearly',
    expiresDate: Date.parse('2099-01-01'), signedDate: Date.parse('2027-01-15T10:00:00.000Z') })).toString('base64url');
  assert.strictEqual(avec(`${enTete}.${truque}.${signature}`).acces, false);
});

test('la vraie racine d\'Apple refuse la chaîne de test', () => {
  assert.strictEqual(verifierLaPreuve(preuve(), { maintenant: MAINTENANT }).valide, false);
});

test('sans preuve : refusé une fois la bascule faite, compté et toléré avant', () => {
  assert.deepStrictEqual(decider({ exiger: true }), { acces: false, motif: 'sans_preuve' });
  assert.deepStrictEqual(decider({ exiger: false }), { acces: true, motif: 'sans_preuve' });
  assert.strictEqual(avec('n.importe.quoi', false).acces, true, 'avant la bascule, une preuve illisible est tolérée');
  assert.strictEqual(avec('n.importe.quoi', true).acces, false);
});

test('un compte de la maison passe sans abonnement', () => {
  assert.deepStrictEqual(decider({ admin: true, exiger: true }), { acces: true, motif: 'admin' });
});

test('le socle passe avant la consigne de l\'app, et dit les trois choses', () => {
  const systeme = avecSocle('Tu es le coach de Léa.');
  assert.ok(systeme.startsWith(SOCLE));
  assert.ok(systeme.endsWith('Tu es le coach de Léa.'));
  assert.match(SOCLE, /tu es une IA/);
  assert.match(SOCLE, /jamais d'avis médical/);
  assert.match(SOCLE, /112/);
});
