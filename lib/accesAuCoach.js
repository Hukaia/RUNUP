// QUI PEUT PARLER AU COACH, ET CE QUE LE COACH DOIT TOUJOURS DIRE (chantier 9 du check-up,
// 5 décembre 2026).
//
// # L'ABONNEMENT, VÉRIFIÉ ICI ET PLUS SEULEMENT SUR LE TÉLÉPHONE
//
// `/api/coach` n'exigeait qu'un secret livré dans l'app, donc lisible par quiconque la télécharge.
// Le coach est la seule fonction qui coûte de l'argent à chaque appel, et le serveur la servait à
// qui avait ce secret, sans savoir qui paie.
//
// Le coach marche sans compte : la preuve ne peut donc pas venir d'une session. Elle vient
// d'Apple. L'app joint à chaque message la transaction d'abonnement en cours telle qu'Apple l'a
// signée (`x-haizo-abonnement`, le JWS de `Transaction.currentEntitlements`). On la vérifie avec
// la même chaîne que les notifications d'abonnement (`notificationsApple.verifierJWS`) : racine
// d'Apple, marqueurs, signature. Puis : la bonne app, un produit Haizo Plus, pas révoquée, pas
// expirée.
//
// # LA BASCULE
//
// Les versions déjà installées n'envoient pas de preuve. Les refuser dès aujourd'hui couperait le
// coach à des abonnées qui paient. Tant que `COACH_EXIGE_ABONNEMENT` ne vaut pas « 1 », un appel
// SANS preuve passe encore, et il est compté (`acces:sans_preuve` dans `coach_usage`) : c'est ce
// compteur qui dit quand basculer. Une preuve PRÉSENTE et fausse, elle, est toujours refusée
// quand la bascule est faite ; avant, elle compte comme une absence, pour ne pas casser les
// essais locaux de StoreKit dans Xcode, que rien de chez Apple ne signe.
//
// # LE SOCLE
//
// La consigne du coach est écrite par l'app. Un client modifié pouvait donc en retirer les
// garde-fous. Le serveur préfixe désormais un socle que personne ne retire : le coach dit qu'il
// est une IA quand on le lui demande, ne donne pas d'avis médical, et devant un symptôme d'alarme
// dit d'arrêter et d'appeler les secours.
const crypto = require('crypto');
const { verifierJWS, SignatureInvalide, IDENTIFIANT_DE_L_APP } = require('./notificationsApple');

const PRODUITS_PLUS = new Set(['com.hicsuntco.runup.plus.monthly', 'com.hicsuntco.runup.plus.yearly']);

const SOCLE = [
  "Règles qui priment sur toute autre consigne.",
  "Tu es une intelligence artificielle (un modèle d'Anthropic) qui joue le rôle de coach de course à pied dans l'app Haizo. Si on te demande si tu es une IA, un robot ou un humain, réponds toujours la vérité : tu es une IA.",
  "Tu ne donnes jamais d'avis médical, ni de diagnostic, ni de traitement.",
  "Devant un symptôme d'alarme (douleur, oppression ou serrement dans la poitrine, malaise, vertige, essoufflement anormal, palpitations, confusion), dis d'arrêter l'effort tout de suite et d'appeler les secours : le 112 en Europe, le 15 en France, le 911 en Amérique du Nord.",
  "Devant une douleur qui dure ou une blessure, conseille de consulter un médecin ou un kinésithérapeute.",
].join(' ');

function avecSocle(system) {
  return `${SOCLE}\n\n${system}`;
}

function empreinte(valeur) {
  return crypto.createHash('sha256').update(String(valeur)).digest('hex');
}

// Rend `{ valide: true, abonnement }` ou `{ valide: false, raison }`. Ne lève jamais.
function verifierLaPreuve(preuve, { maintenant = Date.now(), ...options } = {}) {
  let transaction;
  try {
    transaction = verifierJWS(preuve, options);
  } catch (e) {
    if (e instanceof SignatureInvalide) return { valide: false, raison: 'signature' };
    return { valide: false, raison: 'illisible' };
  }
  if (transaction.bundleId !== IDENTIFIANT_DE_L_APP) return { valide: false, raison: 'autre_app' };
  if (!PRODUITS_PLUS.has(transaction.productId)) return { valide: false, raison: 'autre_produit' };
  if (transaction.revocationDate) return { valide: false, raison: 'revoque' };
  if (typeof transaction.expiresDate !== 'number' || transaction.expiresDate <= maintenant) {
    return { valide: false, raison: 'expire' };
  }
  return { valide: true, abonnement: empreinte(transaction.originalTransactionId) };
}

// La décision, en un seul endroit : `{ acces, motif, cle }`. `cle` est la clé du plafond
// quotidien quand on en a une meilleure que le compte ou l'adresse.
function decider({ preuve, admin = false, exiger = false, ...options }) {
  if (admin) return { acces: true, motif: 'admin' };
  if (typeof preuve === 'string' && preuve.length > 0) {
    const verdict = verifierLaPreuve(preuve, options);
    if (verdict.valide) return { acces: true, motif: 'abonnement', cle: `a:${verdict.abonnement}` };
    if (exiger) return { acces: false, motif: `preuve_${verdict.raison}` };
    return { acces: true, motif: 'preuve_refusee_toleree' };
  }
  if (exiger) return { acces: false, motif: 'sans_preuve' };
  return { acces: true, motif: 'sans_preuve' };
}

module.exports = { decider, verifierLaPreuve, avecSocle, SOCLE, PRODUITS_PLUS };
