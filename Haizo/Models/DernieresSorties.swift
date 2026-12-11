import Foundation

/// CE QUE LE COACH SAIT DE TES DEUX DERNIÈRES SEMAINES (décidé par Charlotte le 6 décembre 2026).
///
/// Le coach ne recevait aucune sortie passée : il répondait sur un profil et une séance du jour,
/// et l'offre promettait à tort qu'il « avait lu tes dernières séances ». Il reçoit maintenant, au
/// plus, les dix sorties des quatorze derniers jours, et les derniers ressentis donnés au débrief.
///
/// Le strict nécessaire pour conseiller : le jour, la discipline, la distance, la durée. JAMAIS le
/// tracé, l'heure, la fréquence cardiaque, les calories ni le titre. Ce qui part est dit dans
/// l'accord (`AccordDuCoach`, version 2) et dans la politique de confidentialité.
///
/// En français, comme toute la consigne : c'est la consigne qui dit au coach dans quelle langue
/// répondre (`CoachLanguage.styleDirective`).
enum DernieresSorties {
    struct Sortie: Equatable {
        let date: Date
        let discipline: Discipline
        let distanceKm: Double
        let secondes: Int
    }

    static let jours = 14
    static let maximum = 10

    static func resume(_ sorties: [Sortie], severitesDesRessentis: [Int], maintenant: Date,
                       calendrier: Calendar = .current) -> String {
        let debut = calendrier.date(byAdding: .day, value: -jours, to: maintenant) ?? maintenant
        let retenues = sorties
            .filter { $0.date >= debut && $0.date <= maintenant }
            .sorted { $0.date > $1.date }
            .prefix(maximum)

        var phrases: [String] = []
        if retenues.isEmpty {
            phrases.append("Aucune sortie enregistrée ces \(jours) derniers jours.")
        } else {
            let lignes = retenues.map { ligne($0, calendrier: calendrier) }
            phrases.append("Ses sorties des \(jours) derniers jours, de la plus récente à la plus ancienne : "
                           + lignes.joined(separator: " ; ") + ".")
        }
        // `recentRPESeverities` : 0 = facile … 3 = trop dur, du plus ancien au plus récent.
        let ressentis = severitesDesRessentis.compactMap { RPE(rawValue: 3 - $0) }.map(nom)
        if !ressentis.isEmpty {
            phrases.append("Ses derniers ressentis au débrief, du plus ancien au plus récent : "
                           + ressentis.joined(separator: ", ") + ".")
        }
        return phrases.joined(separator: " ")
    }

    private static func ligne(_ s: Sortie, calendrier: Calendar) -> String {
        // Le fuseau se donne à l'initialiseur : le modificateur `.timeZone(_:)` d'un FormatStyle
        // sert à AFFICHER le fuseau (« UTC+1 »), pas à le choisir, et ne prend pas une `TimeZone`.
        let jour = s.date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted,
                                                     locale: Locale(identifier: "fr_FR"),
                                                     calendar: calendrier,
                                                     timeZone: calendrier.timeZone))
        let duree = "\(max(1, Int((Double(s.secondes) / 60).rounded()))) min"
        guard s.distanceKm > 0 else { return "\(jour), \(nom(s.discipline)), \(duree)" }
        let km = s.distanceKm.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "fr_FR")))
        return "\(jour), \(nom(s.discipline)), \(km) km en \(duree)"
    }

    private static func nom(_ d: Discipline) -> String {
        switch d {
        case .run: return "course"
        case .trail: return "trail"
        case .bike: return "vélo"
        case .swim: return "nage"
        }
    }

    private static func nom(_ r: RPE) -> String {
        switch r {
        case .facile: return "facile"
        case .justeBien: return "juste bien"
        case .dur: return "dur"
        case .tropDur: return "trop dur"
        }
    }
}
