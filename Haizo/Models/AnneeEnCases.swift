import Foundation

/// TON ANNÉE, JOUR PAR JOUR (deuxième passe, 14 décembre 2026).
///
/// Cinquante-trois semaines en colonnes, sept jours en rangées, la plus récente à droite : chaque
/// jour est une case, plus pleine les jours où l'on a couru loin. C'est l'image d'une année
/// d'entraînement qu'on reconnaît d'un coup d'œil, et qu'on a envie de remplir.
///
/// Toutes les disciplines comptent : un jour de vélo ou de natation est un jour où l'on a bougé.
/// Une activité sans distance (renforcement, HYROX en salle) remplit la case au premier niveau.
enum AnneeEnCases {
    static let semaines = 53
    static let joursParSemaine = 7
    /// Au-delà d'aujourd'hui : pas de case.
    static let horsPeriode = -1

    /// Le niveau d'un jour : 0 rien, 1 moins de 5 km (ou une activité sans distance), 2 moins de
    /// 10 km, 3 au-delà.
    static func niveau(km: Double, aBouge: Bool) -> Int {
        guard aBouge else { return 0 }
        if km < 5 { return 1 }
        if km < 10 { return 2 }
        return 3
    }

    /// `[semaine][jour]`, la semaine 0 la plus ancienne, le jour 0 le lundi.
    static func cases(activites: [(date: Date, km: Double)], maintenant: Date,
                      calendrier: Calendar = .current) -> [[Int]] {
        let aujourdhui = calendrier.startOfDay(for: maintenant)
        let rang = (calendrier.component(.weekday, from: aujourdhui) + 5) % 7
        guard let lundi = calendrier.date(byAdding: .day, value: -rang, to: aujourdhui),
              let premier = calendrier.date(byAdding: .weekOfYear, value: -(semaines - 1), to: lundi)
        else { return [] }

        var parJour: [Date: Double] = [:]
        for activite in activites {
            let jour = calendrier.startOfDay(for: activite.date)
            guard jour >= premier, jour <= aujourdhui else { continue }
            parJour[jour, default: 0] += max(0, activite.km)
        }

        return (0..<semaines).map { semaine in
            (0..<joursParSemaine).map { jour in
                guard let date = calendrier.date(byAdding: .day, value: semaine * joursParSemaine + jour, to: premier)
                else { return horsPeriode }
                if date > aujourdhui { return horsPeriode }
                guard let km = parJour[date] else { return 0 }
                return niveau(km: km, aBouge: true)
            }
        }
    }

    /// Le premier jour de la grille (le lundi de la semaine la plus ancienne).
    static func debut(maintenant: Date, calendrier: Calendar = .current) -> Date? {
        let aujourdhui = calendrier.startOfDay(for: maintenant)
        let rang = (calendrier.component(.weekday, from: aujourdhui) + 5) % 7
        return calendrier.date(byAdding: .day, value: -rang, to: aujourdhui)
            .flatMap { calendrier.date(byAdding: .weekOfYear, value: -(semaines - 1), to: $0) }
    }
}
