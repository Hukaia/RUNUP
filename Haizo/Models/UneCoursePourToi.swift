import Foundation

/// « UNE COURSE POUR TOI » (chantier C du plan pratique, 11 décembre 2026).
///
/// Qui s'inscrit pour progresser, perdre du poids ou rester en forme n'était jamais invité à viser
/// une course : rien ne menait d'un objectif sans date vers un dossard. Charlotte : « que ça leur
/// donne envie de faire des courses par la suite ».
///
/// L'accueil propose donc, à qui suit un objectif SANS date, trois courses sur route à sa portée :
/// - une distance qui convient à son niveau déclaré (jusqu'au 10 km pour une débutante, au semi
///   pour une coureuse régulière, au marathon pour une confirmée) ;
/// - assez loin pour s'y préparer, pas si loin qu'elle n'y croie plus : six à seize semaines ;
/// - des inscriptions qui ne sont ni closes ni complètes.
/// Toucher une course ouvre sa page, où « Je prépare cette course » cale le programme dessus.
/// « Pas maintenant » la retire pour trente jours.
enum UneCoursePourToi {
    static let semainesMinimum = 6
    static let semainesMaximum = 16
    static let combien = 3
    static let joursDeRepos = 30
    /// Le plus court format qu'on propose : un 5 km. En dessous, ce sont des courses d'enfants.
    static let distanceMinimale = 4.8

    /// Cette proposition ne concerne que les objectifs sans date.
    static func concerne(_ objectif: GoalType) -> Bool { !objectif.periodiseVersUneDate }

    /// La plus longue distance proposée, selon le niveau déclaré.
    static func distanceMaximale(pour niveau: ExperienceLevel) -> Double {
        switch niveau {
        case .debutante: return 10.3
        case .intermediaire: return 21.3
        case .confirmee: return 42.5
        }
    }

    /// Le format proposé dans une course : le plus long qui reste à sa portée.
    static func formatPropose(_ course: RaceEvent, niveau: ExperienceLevel) -> Double? {
        let plafond = distanceMaximale(pour: niveau)
        return course.formats.filter { $0 >= distanceMinimale && $0 <= plafond }.max()
    }

    static func choisir(parmi courses: [RaceEvent], niveau: ExperienceLevel,
                        maintenant: Date = .now, calendrier: Calendar = .current) -> [RaceEvent] {
        guard let debut = calendrier.date(byAdding: .day, value: semainesMinimum * 7, to: maintenant),
              let fin = calendrier.date(byAdding: .day, value: semainesMaximum * 7, to: maintenant)
        else { return [] }
        let retenues = courses.filter { course in
            guard course.discipline == "run", let jour = course.jour, jour >= debut, jour <= fin else { return false }
            if let statut = course.registrationStatus, statut == "complete" || statut == "fermee" { return false }
            return formatPropose(course, niveau: niveau) != nil
        }
        return Array(retenues.sorted { ($0.jour ?? .distantFuture) < ($1.jour ?? .distantFuture) }.prefix(combien))
    }

    /// « Dans 9 semaines ».
    static func semainesAvant(_ course: RaceEvent, maintenant: Date = .now) -> Int? {
        guard let jour = course.jour else { return nil }
        return max(0, Int(jour.timeIntervalSince(maintenant) / (7 * 86_400)))
    }

    // MARK: Pas maintenant

    static let cle = "haizo.uneCoursePourToi.pasMaintenant"

    static func estMasquee(_ defaults: UserDefaults = .standard, maintenant: Date = .now) -> Bool {
        guard let depuis = defaults.object(forKey: cle) as? Date else { return false }
        return maintenant < depuis.addingTimeInterval(Double(joursDeRepos) * 86_400)
    }

    static func masquer(_ defaults: UserDefaults = .standard, maintenant: Date = .now) {
        defaults.set(maintenant, forKey: cle)
    }
}
