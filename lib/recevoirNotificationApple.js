// Le gestionnaire de `/api/appstore` : Apple y poste ses notifications d'abonnement. Voir
// `lib/notificationsApple.js` pour ce qui est vérifié et pourquoi, et `db/schema.sql`
// (`abonnements_apple`) pour ce qui est gardé.
//
// Il vit dans `lib/` et `api/events.js` l'appelle, comme `lib/rapportsEntrants.js` : Vercel
// compte un fichier sous `api/` pour une fonction, et les douze places du plan Hobby sont prises.
//
// # LES RÉPONSES, PARCE QU'APPLE LES LIT
//
// Apple réessaie (cinq fois, sur trois jours) tant qu'il ne reçoit pas un 200. Donc :
//   • 200 quand la ligne est écrite, quand elle l'était déjà (une seconde livraison), et quand la
//     notification concerne une autre app : réessayer n'y changerait rien ;
//   • 400 quand la signature ne vient pas d'Apple : ce n'est pas Apple qui parle ;
//   • 500 (par `withErrorHandling`) quand la base ne répond pas : là, réessayer est exactement ce
//     qu'il faut, et rien n'est perdu.
const { sql } = require('./db');
const { lireNotification, SignatureInvalide } = require('./notificationsApple');

// Comme les statistiques d'usage : 400 jours, de quoi comparer une année d'abonnements annuels à
// la suivante. Purge opportuniste, au même rythme que celle d'`api/events.js`.
const JOURS_DE_CONSERVATION = 400;

async function recevoirNotificationApple(req, res, options = {}) {
  let ligne;
  try {
    ligne = lireNotification(req.body.signedPayload, options);
  } catch (erreur) {
    if (erreur instanceof SignatureInvalide) return res.status(400).json({ error: 'invalid_signature' });
    throw erreur;
  }
  if (!ligne) return res.status(200).json({ ok: true, ignored: true });

  await sql`
    INSERT INTO abonnements_apple (notification_uuid, type, sous_type, environnement, produit, abonnement,
      offre_type, offre_remise, prix_milliemes, devise, renouvellement_auto, expire_le, signee_le)
    VALUES (${ligne.notificationUuid}, ${ligne.type}, ${ligne.sousType}, ${ligne.environnement},
      ${ligne.produit}, ${ligne.abonnement}, ${ligne.offreType}, ${ligne.offreRemise},
      ${ligne.prixMilliemes}, ${ligne.devise}, ${ligne.renouvellementAuto}, ${ligne.expireLe},
      ${ligne.signeeLe})
    ON CONFLICT (notification_uuid) DO NOTHING
  `;

  if (Math.random() < 0.01) {
    await sql`DELETE FROM abonnements_apple WHERE recue_le < now() - make_interval(days => ${JOURS_DE_CONSERVATION})`
      .catch(() => {});
  }
  return res.status(200).json({ ok: true });
}

module.exports = { recevoirNotificationApple };
