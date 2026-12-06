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
    /// VERSION 2 (6 décembre 2026) : le coach reçoit aussi les sorties des deux dernières
    /// semaines et les derniers ressentis (`DernieresSorties`). Un accord donné pour la version 1
    /// ne couvrait pas ces données : il ne vaut plus, la question revient une fois, et elle dit ce
    /// qui a changé (`nouveaute`).
    static let cle = "haizo.coach.accord.v2"
    static let cleDeLaVersionPrecedente = "haizo.coach.accord.v1"

    static func estDonne(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: cle) != nil
    }

    /// Accordé pour la version 1, pas encore pour celle-ci.
    static func aAccepteLaVersionPrecedente(_ defaults: UserDefaults = .standard) -> Bool {
        !estDonne(defaults) && defaults.object(forKey: cleDeLaVersionPrecedente) != nil
    }

    static func donner(_ defaults: UserDefaults = .standard, le date: Date = .now) {
        defaults.set(date, forKey: cle)
        defaults.removeObject(forKey: cleDeLaVersionPrecedente)
    }

    static func retirer(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: cle)
        defaults.removeObject(forKey: cleDeLaVersionPrecedente)
    }

    static var titre: String { String(localized: "Ton coach est une IA") }

    static var ceQuiPart: String {
        String(localized: "Le coach Haizo est une intelligence artificielle, un modèle d'Anthropic. Pour te répondre, tes messages, un résumé de ton profil (prénom, âge, objectif, programme, et ton poids ou ta blessure si tu les as indiqués) et tes sorties des deux dernières semaines (jour, discipline, distance, durée, ressenti) sont envoyés à Anthropic. Jamais ton tracé ni ton cœur. Ce n'est pas un avis médical.")
    }

    /// Pour qui avait accepté la version 1 : ce qui part de plus, avant de redemander.
    static var nouveaute: String {
        String(localized: "Nouveau : le coach lit aussi tes sorties des deux dernières semaines, pour des conseils qui en tiennent compte. Ton accord est redemandé pour ça.")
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
