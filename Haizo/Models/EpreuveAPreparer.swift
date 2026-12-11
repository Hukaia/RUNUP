import Foundation

/// LES QUATRE COURSES QU'ON PEUT DIRE VOULOIR PRÉPARER EN S'INSCRIVANT (11 décembre 2026).
///
/// Depuis le 18 novembre, l'inscription n'offrait qu'un « Préparer une course » qui menait au
/// calendrier tout entier : le trail et le triathlon n'apparaissaient plus nulle part dans la
/// liste des objectifs (Charlotte : « où sont passés le triathlon et le trail ? »). Chacune est de
/// nouveau un choix, et mène au calendrier déjà filtré sur sa discipline ; la course choisie y
/// cale le programme (`ProgrammePourUneCourse`).
///
/// La valeur brute est la discipline telle que le calendrier l'écrit (`races.discipline`).
enum EpreuveAPreparer: String, CaseIterable, Identifiable {
    case route = "run"
    case trail
    case triathlon
    case hyrox

    var id: String { rawValue }

    /// L'objectif dont elle relève : c'est lui qui dit combien de jours par semaine il faut.
    var objectif: GoalType {
        switch self {
        case .route, .trail: return .race
        case .triathlon: return .triathlon
        case .hyrox: return .hyrox
        }
    }

    var titre: String {
        switch self {
        case .route: return String(localized: "Préparer une course sur route")
        case .trail: return String(localized: "Préparer un trail ou un ultra")
        case .triathlon: return GoalType.triathlon.title
        case .hyrox: return GoalType.hyrox.title
        }
    }
}
