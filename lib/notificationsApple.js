// LES NOTIFICATIONS D'ABONNEMENT D'APPLE (App Store Server Notifications, version 2).
//
// # POURQUOI ELLES EXISTENT ICI (5 décembre 2026, chantier 1 du check-up)
//
// Le serveur ne savait RIEN des abonnements. Les essais, les conversions, les résiliations et les
// remboursements n'existaient que dans le tableau de bord d'Apple, qui montre des totaux et pas
// des parcours : impossible d'y lire combien d'essais deviennent payants, ni après combien de
// temps on résilie. L'app, elle, ne voit que l'achat ; un renouvellement ou une résiliation se
// passent sans elle.
//
// Apple sait prévenir un serveur de chacun de ces moments. Il suffit de lui donner une adresse
// dans App Store Connect (Informations sur l'app, Notifications du serveur App Store). Cette
// adresse est `/api/appstore`, réécrite vers `api/events.js` par `vercel.json` : le plan Hobby
// de Vercel compte douze fonctions et il y en a douze (voir l'en-tête de `api/events.js`).
//
// # CE QUI EST GARDÉ, ET CE QUI NE L'EST PAS
//
// Une ligne par notification, rattachée à RIEN de personnel : ni compte Haizo, ni identifiant
// d'appareil, ni adresse. Le seul lien entre deux notifications du même abonnement est une
// empreinte SHA-256 de son numéro de transaction d'origine. Elle suffit à dire « cet essai est
// devenu payant » ou « cet abonnement a duré trois mois », et ne dit pas à qui il appartient.
// Le prix et la devise sont gardés pour le chiffre d'affaires, le pays de la boutique ne l'est pas.
//
// # POURQUOI ON VÉRIFIE TOUT
//
// L'adresse est publique et n'exige aucun jeton : n'importe qui peut y poster. Ce qui distingue
// Apple d'un imposteur, c'est la signature. Chaque notification est un JWS signé en ES256 par un
// certificat d'Apple, et porte sa chaîne complète (feuille, intermédiaire, racine) dans l'en-tête
// `x5c`. On vérifie, dans l'ordre que décrit Apple :
//   1. la racine est EXACTEMENT « Apple Root CA - G3 » (par son empreinte, connue d'avance) ;
//   2. chaque maillon est signé par le suivant, et tous sont valides à la date de signature ;
//   3. l'intermédiaire et la feuille portent les marqueurs d'Apple (deux OID) ;
//   4. la signature du message est celle de la feuille.
// Les deux pièces intérieures (la transaction et le renouvellement) sont des JWS à leur tour, et
// passent par la même vérification. Un message qui échoue à une seule étape est refusé entier.
const crypto = require('crypto');

// L'empreinte SHA-256 d'« Apple Root CA - G3 », relevée le 5 décembre 2026 sur le certificat
// publié par Apple (www.apple.com/certificateauthority/AppleRootCA-G3.cer), valable jusqu'en 2039.
const RACINE_APPLE_G3 =
  '63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79';

// Les deux marqueurs qu'Apple pose sur ses certificats de signature, encodés en DER (étiquette
// 06, longueur 0A, puis l'OID). Leur présence se lit dans les octets du certificat : Node n'expose
// pas les extensions une par une.
//   1.2.840.113635.100.6.11.1 : la feuille, « signature des reçus de l'App Store ».
//   1.2.840.113635.100.6.2.1  : l'intermédiaire, « Apple Worldwide Developer Relations ».
const OID_FEUILLE = Buffer.from('060a2a864886f76364060b01', 'hex');
const OID_INTERMEDIAIRE = Buffer.from('060a2a864886f76364060201', 'hex');

const IDENTIFIANT_DE_L_APP = 'com.hicsuntco.runup';

class SignatureInvalide extends Error {}

function base64url(texte) {
  return Buffer.from(texte, 'base64url');
}

function lireJSON(morceau) {
  try {
    return JSON.parse(base64url(morceau).toString('utf8'));
  } catch {
    throw new SignatureInvalide('morceau illisible');
  }
}

function valideA(certificat, date) {
  return new Date(certificat.validFrom) <= date && date <= new Date(certificat.validTo);
}

// Vérifie un JWS signé par Apple et rend son contenu. Lève `SignatureInvalide` au moindre doute.
// `racine` n'existe que pour les tests, qui signent avec une chaîne fabriquée.
function verifierJWS(jws, { racine = RACINE_APPLE_G3 } = {}) {
  if (typeof jws !== 'string') throw new SignatureInvalide('pas une chaîne');
  const morceaux = jws.split('.');
  if (morceaux.length !== 3) throw new SignatureInvalide('pas un JWS');
  const [enTete, contenu, signature] = morceaux;
  const entete = lireJSON(enTete);
  if (entete.alg !== 'ES256') throw new SignatureInvalide('algorithme refusé');
  if (!Array.isArray(entete.x5c) || entete.x5c.length !== 3) throw new SignatureInvalide('chaîne absente');

  let feuille, intermediaire, sommet;
  try {
    [feuille, intermediaire, sommet] = entete.x5c.map((c) => new crypto.X509Certificate(Buffer.from(c, 'base64')));
  } catch {
    throw new SignatureInvalide('certificat illisible');
  }

  if (sommet.fingerprint256 !== racine) throw new SignatureInvalide('racine inconnue');
  if (!sommet.verify(sommet.publicKey)) throw new SignatureInvalide('racine mal signée');
  if (!intermediaire.ca || !intermediaire.verify(sommet.publicKey)) throw new SignatureInvalide('intermédiaire refusé');
  if (feuille.ca || !feuille.verify(intermediaire.publicKey)) throw new SignatureInvalide('feuille refusée');
  if (!intermediaire.raw.includes(OID_INTERMEDIAIRE)) throw new SignatureInvalide('intermédiaire sans marqueur');
  if (!feuille.raw.includes(OID_FEUILLE)) throw new SignatureInvalide('feuille sans marqueur');

  const donnees = lireJSON(contenu);
  // La date qui compte est celle de la signature : une notification renvoyée par Apple plusieurs
  // jours après (il réessaie quand on ne répond pas 200) reste valable si elle l'était en partant.
  const date = typeof donnees.signedDate === 'number' ? new Date(donnees.signedDate) : new Date();
  for (const certificat of [feuille, intermediaire, sommet]) {
    if (!valideA(certificat, date)) throw new SignatureInvalide('certificat hors de sa période');
  }

  const bonne = crypto.verify(
    'sha256',
    Buffer.from(`${enTete}.${contenu}`),
    { key: feuille.publicKey, dsaEncoding: 'ieee-p1363' },
    base64url(signature)
  );
  if (!bonne) throw new SignatureInvalide('signature fausse');
  return donnees;
}

function empreinte(valeur) {
  return crypto.createHash('sha256').update(String(valeur)).digest('hex');
}

function date(ms) {
  return typeof ms === 'number' && Number.isFinite(ms) ? new Date(ms).toISOString() : null;
}

function nombre(valeur) {
  return typeof valeur === 'number' && Number.isFinite(valeur) ? Math.round(valeur) : null;
}

function texte(valeur, max = 64) {
  return typeof valeur === 'string' && valeur.length > 0 ? valeur.slice(0, max) : null;
}

// Rend la ligne à enregistrer, ou `null` pour une notification qui ne concerne pas Haizo (une
// autre app du même compte développeur, si un jour l'adresse est partagée). Lève
// `SignatureInvalide` si quoi que ce soit ne vient pas d'Apple.
function lireNotification(signedPayload, options = {}) {
  const notification = verifierJWS(signedPayload, options);
  const donnees = notification.data;
  // Les notifications de synthèse (une extension de renouvellement accordée à tous) n'ont pas de
  // `data` : elles ne parlent d'aucun abonnement en particulier, et ne se comptent pas ici.
  if (!donnees || typeof donnees !== 'object') return null;
  if (donnees.bundleId !== IDENTIFIANT_DE_L_APP) return null;
  if (!texte(notification.notificationUUID) || !texte(notification.notificationType)) {
    throw new SignatureInvalide('notification incomplète');
  }

  const transaction = donnees.signedTransactionInfo ? verifierJWS(donnees.signedTransactionInfo, options) : {};
  const renouvellement = donnees.signedRenewalInfo ? verifierJWS(donnees.signedRenewalInfo, options) : {};

  return {
    notificationUuid: texte(notification.notificationUUID),
    type: texte(notification.notificationType),
    sousType: texte(notification.subtype),
    environnement: texte(donnees.environment) || 'Production',
    produit: texte(transaction.productId, 128),
    abonnement: transaction.originalTransactionId ? empreinte(transaction.originalTransactionId) : null,
    offreType: nombre(transaction.offerType),
    offreRemise: texte(transaction.offerDiscountType),
    prixMilliemes: nombre(transaction.price),
    devise: texte(transaction.currency, 8),
    renouvellementAuto:
      renouvellement.autoRenewStatus === 1 ? true : renouvellement.autoRenewStatus === 0 ? false : null,
    expireLe: date(transaction.expiresDate),
    signeeLe: date(notification.signedDate) || new Date().toISOString(),
  };
}

module.exports = { verifierJWS, lireNotification, SignatureInvalide, RACINE_APPLE_G3, IDENTIFIANT_DE_L_APP };
