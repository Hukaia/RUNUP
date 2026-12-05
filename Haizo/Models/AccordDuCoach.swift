import Foundation

/// L'ACCORD AVANT LE PREMIER MESSAGE AU COACH (chantier 9 du check-up, 5 décembre 2026).
///
/// Le coach est une IA d'Anthropic. L'app le présentait comme « un vrai coach, pas un chatbot »,
/// sa consigne lui disait de le nier, et rien dans l'app ne demandait l'accord avant d'envoyer à
/// ce tiers des messages et un résumé du profil (poids, blessure compris). Seule la politique de
/// confidentialité le disait. La règle 5.1.2(i) de l'App Store demande de le dire ET d'obtenir la
/// permission avant ; l'article 50 du règlement européen sur l'IA demande de dire qu'on parle à
/// une IA.
///
/// Rien ne part au coach, écrit ou vocal, tant que cet accord n'est pas donné : `CoachService`
/// le vérifie lui-même, en plus des écrans. Il se retire dans Plus de réglages.
enum AccordDuCoach {
    static let cle = "haizo.coach.accord.v1"

    static func estDonne(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: cle) != nil
    }

    static func donner(_ defaults: UserDefaults = .standard, le date: Date = .now) {
        defaults.set(date, forKey: cle)
    }

    static func retirer(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: cle)
    }

    static var titre: String { String(localized: "Ton coach est une IA") }

    static var ceQuiPart: String {
        String(localized: "Le coach Haizo est une intelligence artificielle, un modèle d'Anthropic. Pour te répondre, tes messages et un résumé de ton profil (prénom, âge, objectif, programme, et ton poids ou ta blessure si tu les as indiqués) sont envoyés à Anthropic. Ce n'est pas un avis médical.")
    }

    static var oui: String { String(localized: "J'accepte, parler au coach") }

    /// Le serveur n'a pas reconnu d'abonnement en cours. Ce n'est pas une panne : réessayer n'y
    /// changera rien, rouvrir l'app relit l'abonnement auprès d'Apple.
    static var abonnementNonVerifie: String {
        String(localized: "Ton abonnement n'a pas pu être vérifié. Rouvre l'app, ou restaure tes achats dans les Réglages.")
    }

    static var sansAccord: String {
        String(localized: "Sans ton accord, rien n'est envoyé. Tu peux le retirer dans les Réglages.")
    }
}
