import Foundation

/// LE PLAN D'ABORD, L'OFFRE ENSUITE (chantier 3 du check-up, 5 décembre 2026).
///
/// # CE QUI SE PASSAIT
///
/// L'offre Haizo Plus s'ouvrait en plein écran au moment exact où l'inscription se terminait, à
/// la place du plan qu'on venait de construire, en même temps que l'alerte des notifications. Et
/// sans abonnement, le plan restait verrouillé sauf la séance du jour : on demandait de payer
/// avant d'avoir montré quoi que ce soit. C'est la première des trois raisons de désinstaller
/// écrites dans CHECKUP.md.
///
/// # CE QUI SE PASSE
///
/// Les trois premiers jours après l'inscription, le plan complet est ouvert : la semaine, les
/// séances qui viennent, le déplacement d'une séance, la préparation d'une course. Le coach
/// reste réservé à Haizo Plus : chaque message coûte un appel au modèle.
///
/// L'offre est proposée une fois, au premier des deux moments où l'app a montré ce qu'elle
/// fait : la première course terminée (le plan vient de la compter), ou la fin des trois jours.
/// Elle reste aussi à un geste sur chaque fonction réservée, comme avant.
///
/// Une personne inscrite avant cette version n'a pas de date de début : rien ne change pour elle.
enum Decouverte {
    /// Trois jours : assez pour voir sa semaine et courir sa première séance, assez court pour que
    /// l'offre arrive pendant qu'on s'en souvient.
    static let duree: TimeInterval = 3 * 24 * 3600

    static let cleDuDebut = "haizo.decouverte.debut.v1"

    /// L'offre d'ouverture a-t-elle déjà été montrée ? La même clé que l'ancienne offre de fin
    /// d'inscription : qui l'a vue ne la reverra pas.
    static let cleDeLOffreProposee = "paywall.introShown.v1"

    static func offreDejaProposee(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: cleDeLOffreProposee)
    }

    /// Le moment de l'inscription. Posé une seule fois : refaire l'inscription ne rouvre rien.
    static func commencer(maintenant: Date = .now, defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: cleDuDebut) == nil else { return }
        defaults.set(maintenant, forKey: cleDuDebut)
    }

    static func debut(defaults: UserDefaults = .standard) -> Date? {
        defaults.object(forKey: cleDuDebut) as? Date
    }

    static func fin(defaults: UserDefaults = .standard) -> Date? {
        debut(defaults: defaults)?.addingTimeInterval(duree)
    }

    /// Le plan est-il ouvert par la découverte ? Une horloge qui recule avant le début ne l'ouvre
    /// pas : la date posée fait foi.
    static func enCours(maintenant: Date = .now, defaults: UserDefaults = .standard) -> Bool {
        guard let debut = debut(defaults: defaults), let fin = fin(defaults: defaults) else { return false }
        return maintenant >= debut && maintenant < fin
    }

    /// La découverte a eu lieu et elle est finie : c'est l'un des deux moments de l'offre.
    static func estTerminee(maintenant: Date = .now, defaults: UserDefaults = .standard) -> Bool {
        guard let fin = fin(defaults: defaults) else { return false }
        return maintenant >= fin
    }

    /// Ce que la découverte ouvre. Le coach n'en fait pas partie.
    static func ouvre(_ feature: PlusFeature) -> Bool {
        switch feature {
        case .adaptivePlan, .raceGoal: return true
        case .coach, .voiceCoach, .predictions, .trainingLoad: return false
        }
    }
}
