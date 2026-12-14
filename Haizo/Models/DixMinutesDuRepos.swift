import Foundation

/// LES DIX MINUTES DES JOURS DE REPOS (chantier « la signature », 14 décembre 2026).
///
/// Un jour de repos, l'accueil disait « Off » et n'avait rien d'autre à offrir : l'app n'avait
/// aucune raison d'être ouverte. Ce n'est pas faute de quoi faire — le gainage, les hanches et
/// les mollets sont ce que la course à pied travaille le moins et ce qui la protège le plus.
///
/// # Ce que ce n'est PAS
///
/// Ni une séance, ni de l'intensité. Un jour de repos reste un jour de repos : dix minutes au
/// sol, sans matériel, sans essoufflement. Rien n'est ajouté au plan ni compté dans sa charge,
/// et rien ne se propose la veille de la course.
///
/// # Quatre programmes, choisis par l'objectif
///
/// - **La course** (préparer une course, progresser, reprendre, rester en forme, duathlon) :
///   gainage, fessiers, mollets, hanches.
/// - **Le trail** : la même base, plus de fessiers sur une jambe, la chaise et l'équilibre, pour
///   les descentes.
/// - **Le triathlon** : le dos et les épaules, pour la natation, avec le gainage.
/// - **HYROX** : de la mobilité. Les jours de travail ont déjà leur part de force ; le repos sert
///   à récupérer des stations.
enum DixMinutesDuRepos {

    struct Mouvement: Equatable, Sendable {
        let nom: String
        let dose: String
    }

    enum Programme: Equatable, Sendable {
        case course, trail, triathlon, hyrox
    }

    static func programme(pour objectif: GoalType) -> Programme {
        switch objectif {
        case .ultraTrail: return .trail
        case .triathlon: return .triathlon
        case .hyrox: return .hyrox
        case .race, .progress, .restart, .weight, .health, .duathlon: return .course
        }
    }

    /// Ce qu'on travaille, en quelques mots, sous le titre.
    static func sujet(_ programme: Programme) -> String {
        switch programme {
        case .course: return String(localized: "Gainage, fessiers et mollets : ce qui protège tes foulées.")
        case .trail: return String(localized: "Gainage et hanches : ce qui tient tes genoux dans les descentes.")
        case .triathlon: return String(localized: "Gainage, dos et épaules : ce qui tient ta nage et ta position sur le vélo.")
        case .hyrox: return String(localized: "De la mobilité, pour récupérer des stations.")
        }
    }

    static func mouvements(_ programme: Programme) -> [Mouvement] {
        switch programme {
        case .course:
            return [
                Mouvement(nom: String(localized: "Planche"), dose: String(localized: "3 × 30 s")),
                Mouvement(nom: String(localized: "Pont fessier"), dose: String(localized: "3 × 12")),
                Mouvement(nom: String(localized: "Fentes arrière"), dose: String(localized: "2 × 10 par jambe")),
                Mouvement(nom: String(localized: "Mollets sur une marche"), dose: String(localized: "2 × 15")),
                Mouvement(nom: String(localized: "Fente basse, hanches ouvertes"), dose: String(localized: "1 min par côté")),
            ]
        case .trail:
            return [
                Mouvement(nom: String(localized: "Planche"), dose: String(localized: "3 × 40 s")),
                Mouvement(nom: String(localized: "Pont fessier sur une jambe"), dose: String(localized: "3 × 10 par jambe")),
                Mouvement(nom: String(localized: "Chaise contre le mur"), dose: String(localized: "2 × 45 s")),
                Mouvement(nom: String(localized: "Montées sur une marche"), dose: String(localized: "2 × 12 par jambe")),
                Mouvement(nom: String(localized: "Équilibre sur une jambe"), dose: String(localized: "2 × 30 s par jambe")),
            ]
        case .triathlon:
            return [
                Mouvement(nom: String(localized: "Planche"), dose: String(localized: "3 × 30 s")),
                Mouvement(nom: String(localized: "Superman"), dose: String(localized: "3 × 12")),
                Mouvement(nom: String(localized: "Pompes"), dose: String(localized: "2 × 10")),
                Mouvement(nom: String(localized: "Pont fessier"), dose: String(localized: "3 × 12")),
                Mouvement(nom: String(localized: "Cercles de bras"), dose: String(localized: "2 × 20")),
            ]
        case .hyrox:
            return [
                Mouvement(nom: String(localized: "Rotations du buste, au sol"), dose: String(localized: "10 par côté")),
                Mouvement(nom: String(localized: "Squat profond tenu"), dose: String(localized: "3 × 30 s")),
                Mouvement(nom: String(localized: "Fente basse, hanches ouvertes"), dose: String(localized: "1 min par côté")),
                Mouvement(nom: String(localized: "Gainage sur le côté"), dose: String(localized: "2 × 30 s par côté")),
                Mouvement(nom: String(localized: "Dos rond, dos creux"), dose: String(localized: "2 × 10")),
            ]
        }
    }

    /// Se proposent-elles aujourd'hui ?
    ///
    /// Un jour de repos d'un plan en cours, et jamais la veille de la course : on n'arrive pas au
    /// départ avec des fessiers courbaturés pour dix minutes de gainage.
    static func seProposent(phase: ProgramPhase, jourDeRepos: Bool, demainEstLaCourse: Bool) -> Bool {
        phase == .active && jourDeRepos && !demainEstLaCourse
    }

    // MARK: - « C'est fait »

    /// Le jour où elles ont été faites, rangé sur l'appareil. Une coche du jour, pas une donnée
    /// d'entraînement : rien ne la lit en dehors de l'accueil, et elle ne vaut que pour son jour.
    static let cleDuJourFait = "haizo.dixMinutes.faitLe"

    static func faitesAujourdhui(maintenant: Date = .now, defaults: UserDefaults = .standard,
                                 calendrier: Calendar = .current) -> Bool {
        guard let jour = defaults.object(forKey: cleDuJourFait) as? Date else { return false }
        return calendrier.isDate(jour, inSameDayAs: maintenant)
    }

    static func noterFaites(maintenant: Date = .now, defaults: UserDefaults = .standard) {
        defaults.set(maintenant, forKey: cleDuJourFait)
    }
}
