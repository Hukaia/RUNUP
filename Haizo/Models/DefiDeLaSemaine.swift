import Foundation

/// LE DÉFI DE LA SEMAINE (chantier D du plan pratique, 11 décembre 2026).
///
/// Charlotte veut une app « ludique », qui donne envie de revenir. Le défi est le plus simple qui
/// soit, et le plus juste : faire les séances que le programme a posées cette semaine. Il vient
/// du moteur (`AdaptivePlanEngine.bilanDeLaSemaine`, le même compte que celui qui décide du palier
/// de la semaine suivante), donc il ne demande jamais rien que le plan n'ait pas déjà demandé.
///
/// Rien qui culpabilise : on dit ce qui reste, jamais ce qui manque. Le défi relevé est fêté UNE
/// fois par semaine (vibration et message), au moment où la dernière séance est enregistrée.
enum DefiDeLaSemaine {
    struct Etat: Equatable {
        let faites: Int
        let prevues: Int

        var reste: Int { max(0, prevues - faites) }
        var releve: Bool { prevues > 0 && faites >= prevues }
    }

    static func phrase(_ etat: Etat) -> String {
        if etat.releve {
            return String(localized: "Toutes tes séances de la semaine sont faites. Le programme de la semaine prochaine en tient compte.")
        }
        if etat.faites == 0 {
            return Pluriel.choisir(etat.prevues,
                                   String(localized: "\(etat.prevues) séance au programme cette semaine."),
                                   String(localized: "\(etat.prevues) séances au programme cette semaine."))
        }
        return Pluriel.choisir(etat.reste,
                               String(localized: "Plus que \(etat.reste) séance pour relever le défi."),
                               String(localized: "Plus que \(etat.reste) séances pour relever le défi."))
    }

    // MARK: Fêté une fois

    static let cle = "haizo.defi.dejaFete"

    /// La semaine du programme, de façon unique : son numéro, et le début du programme (un
    /// nouveau programme recommence à la semaine 1).
    static func identifiant(semaine: Int, debutDuProgramme: Date?) -> String {
        "\(semaine)-\(Int(debutDuProgramme?.timeIntervalSince1970 ?? 0))"
    }

    static func doitFeter(_ etat: Etat, semaine: String, _ defaults: UserDefaults = .standard) -> Bool {
        etat.releve && defaults.string(forKey: cle) != semaine
    }

    static func noterFete(semaine: String, _ defaults: UserDefaults = .standard) {
        defaults.set(semaine, forKey: cle)
    }
}
