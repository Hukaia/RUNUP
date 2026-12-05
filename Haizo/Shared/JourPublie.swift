import Foundation

/// LE JOUR QU'UNE SÉANCE PUBLIÉE DÉCRIT (chantier 8 du check-up, 5 décembre 2026).
///
/// Le widget et la montre affichent ce que le téléphone leur a publié la dernière fois qu'il a
/// tourné. Ils ne savaient pas de quel jour il s'agissait : après minuit, tant que l'app restait
/// fermée, ils montraient la séance d'HIER comme celle du jour, au moment exact où on regarde son
/// poignet ou son écran d'accueil le matin.
///
/// Le téléphone publie donc aussi le jour, et la séance du lendemain. Ce fichier dit, pour un
/// instant donné, laquelle des deux vaut : `0` la séance publiée, `1` celle du lendemain, `nil`
/// aucune (plus ancien, ou une horloge revenue en arrière). Compilé dans l'app, le widget et la
/// montre : les trois appliquent la même règle.
enum JourPublie {
    static func ecart(publieLe: Date, maintenant: Date, calendrier: Calendar = .current) -> Int? {
        let jours = calendrier.dateComponents([.day], from: calendrier.startOfDay(for: publieLe),
                                              to: calendrier.startOfDay(for: maintenant)).day
        guard let jours, jours == 0 || jours == 1 else { return nil }
        return jours
    }
}
