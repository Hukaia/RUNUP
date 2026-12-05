// Ce qu'on accepte d'Apple, et ce qu'on refuse à tout le monde d'autre.
//
// `/api/appstore` n'exige aucun jeton : c'est Apple qui y poste, et Apple ne s'authentifie que par
// sa signature. Ces tests sont donc la seule chose qui garantit qu'une ligne de
// `abonnements_apple` vient bien d'Apple. Ils signent avec une chaîne FABRIQUÉE qui imite celle
// d'Apple (tests/fixtures/chaine_apple_test.json), et vérifient chaque maillon un par un : une
// vérification qui oublierait une étape passerait tous les tests « heureux ».
const test = require('node:test');
const assert = require('node:assert');
const crypto = require('crypto');

const {
  verifierJWS,
  lireNotification,
  SignatureInvalide,
  RACINE_APPLE_G3,
  IDENTIFIANT_DE_L_APP,
} = require('../lib/notificationsApple');
const chaine = require('./fixtures/chaine_apple_test.json');

const OPTIONS = { racine: chaine.empreinteRacine };
const cle = crypto.createPrivateKey(chaine.cleDeLaFeuille);
const SIGNEE_LE = Date.parse('2027-01-15T10:00:00.000Z');

function b64url(objet) {
  return Buffer.from(JSON.stringify(objet)).toString('base64url');
}

function signer(contenu, { x5c = [chaine.feuille, chaine.intermediaire, chaine.racine], alg = 'ES256', cleDeSignature = cle } = {}) {
  const enTete = b64url({ alg, x5c });
  const corps = b64url(contenu);
  const signature = crypto.sign('sha256', Buffer.from(`${enTete}.${corps}`), { key: cleDeSignature, dsaEncoding: 'ieee-p1363' });
  return `${enTete}.${corps}.${signature.toString('base64url')}`;
}

function notification({ type = 'SUBSCRIBED', subtype = 'INITIAL_BUY', bundleId = IDENTIFIANT_DE_L_APP, transaction, renouvellement } = {}) {
  return signer({
    notificationType: type,
    subtype,
    notificationUUID: '1b2c3d4e-0000-4000-8000-000000000001',
    signedDate: SIGNEE_LE,
    data: {
      bundleId,
      environment: 'Sandbox',
      signedTransactionInfo: signer(transaction ?? {
        originalTransactionId: '2000000812345678',
        productId: 'com.hicsuntco.runup.plus.yearly',
        offerType: 1,
        offerDiscountType: 'FREE_TRIAL',
        price: 39990,
        currency: 'EUR',
        expiresDate: Date.parse('2027-01-22T10:00:00.000Z'),
        signedDate: SIGNEE_LE,
      }),
      signedRenewalInfo: signer(renouvellement ?? { autoRenewStatus: 1, signedDate: SIGNEE_LE }),
    },
  });
}

function refuse(fn, raison) {
  assert.throws(fn, (e) => e instanceof SignatureInvalide, raison);
}

test('la racine attendue en production est celle d\'Apple Root CA - G3', () => {
  assert.strictEqual(RACINE_APPLE_G3,
    '63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79');
});

test('une notification bien signée devient une ligne sans rien de personnel', () => {
  const ligne = lireNotification(notification(), OPTIONS);
  assert.deepStrictEqual(ligne, {
    notificationUuid: '1b2c3d4e-0000-4000-8000-000000000001',
    type: 'SUBSCRIBED',
    sousType: 'INITIAL_BUY',
    environnement: 'Sandbox',
    produit: 'com.hicsuntco.runup.plus.yearly',
    abonnement: crypto.createHash('sha256').update('2000000812345678').digest('hex'),
    offreType: 1,
    offreRemise: 'FREE_TRIAL',
    prixMilliemes: 39990,
    devise: 'EUR',
    renouvellementAuto: true,
    expireLe: '2027-01-22T10:00:00.000Z',
    signeeLe: '2027-01-15T10:00:00.000Z',
  });
  // Le numéro de transaction lui-même n'est écrit nulle part.
  assert.ok(!JSON.stringify(ligne).includes('2000000812345678'));
});

test('une résiliation garde le lien avec son essai, par la même empreinte', () => {
  const essai = lireNotification(notification(), OPTIONS);
  const fin = lireNotification(notification({ type: 'DID_CHANGE_RENEWAL_STATUS', subtype: 'AUTO_RENEW_DISABLED',
    renouvellement: { autoRenewStatus: 0, signedDate: SIGNEE_LE } }), OPTIONS);
  assert.strictEqual(fin.abonnement, essai.abonnement);
  assert.strictEqual(fin.renouvellementAuto, false);
});

test('la vraie racine d\'Apple refuse une chaîne fabriquée', () => {
  refuse(() => lireNotification(notification()), 'sans option, seule la racine d\'Apple passe');
});

test('un contenu modifié après signature est refusé', () => {
  const [enTete, corps, signature] = notification().split('.');
  const truque = JSON.parse(Buffer.from(corps, 'base64url').toString());
  truque.notificationType = 'REFUND';
  refuse(() => lireNotification(`${enTete}.${b64url(truque)}.${signature}`, OPTIONS), 'contenu modifié');
});

test('une signature faite avec une autre clé est refusée', () => {
  const autre = crypto.generateKeyPairSync('ec', { namedCurve: 'P-256' }).privateKey;
  refuse(() => verifierJWS(signer({ signedDate: SIGNEE_LE }, { cleDeSignature: autre }), OPTIONS), 'autre clé');
});

test('une feuille sans le marqueur d\'Apple est refusée, même bien chaînée', () => {
  const x5c = [chaine.feuilleSansMarqueur, chaine.intermediaire, chaine.racine];
  refuse(() => verifierJWS(signer({ signedDate: SIGNEE_LE }, { x5c }), OPTIONS), 'feuille sans OID');
});

test('une chaîne dans le désordre, ou incomplète, est refusée', () => {
  refuse(() => verifierJWS(signer({ signedDate: SIGNEE_LE }, { x5c: [chaine.intermediaire, chaine.feuille, chaine.racine] }), OPTIONS));
  refuse(() => verifierJWS(signer({ signedDate: SIGNEE_LE }, { x5c: [chaine.feuille, chaine.racine] }), OPTIONS));
});

test('un algorithme autre que ES256 est refusé, « none » compris', () => {
  refuse(() => verifierJWS(signer({ signedDate: SIGNEE_LE }, { alg: 'none' }), OPTIONS));
  refuse(() => verifierJWS(signer({ signedDate: SIGNEE_LE }, { alg: 'HS256' }), OPTIONS));
});

test('une date de signature hors de la validité des certificats est refusée', () => {
  refuse(() => verifierJWS(signer({ signedDate: Date.parse('2001-01-01T00:00:00Z') }), OPTIONS));
});

test('une pièce intérieure mal signée fait refuser toute la notification', () => {
  const [enTete, corps] = notification().split('.');
  const contenu = JSON.parse(Buffer.from(corps, 'base64url').toString());
  const [a, b] = contenu.data.signedTransactionInfo.split('.');
  contenu.data.signedTransactionInfo = `${a}.${b}.${'A'.repeat(86)}`;
  const resigne = signer(contenu);
  assert.ok(enTete);
  refuse(() => lireNotification(resigne, OPTIONS), 'transaction à la signature fausse');
});

test('une notification d\'une autre app est ignorée, pas refusée', () => {
  assert.strictEqual(lireNotification(notification({ bundleId: 'com.exemple.autre' }), OPTIONS), null);
});

test('n\'importe quoi d\'autre est refusé sans planter', () => {
  for (const valeur of [undefined, null, 42, '', 'a.b', 'a.b.c', 'x'.repeat(10)]) {
    refuse(() => lireNotification(valeur, OPTIONS));
  }
});
