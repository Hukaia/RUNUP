import Foundation
import HealthKit
import WorkoutKit

/// LA SÉANCE DU PLAN, SUR L'APPLE WATCH, AVEC SES ÉTAPES (28 décembre 2026).
///
/// Runna, et Strava à travers lui, envoient la séance du jour sur la montre : échauffement,
/// répétitions, récupérations, chacune avec son allure cible, et la montre vibre à chaque
/// changement. La montre de Haizo ne recevait que le titre, l'allure et la durée.
///
/// `SeanceStructuree` décrivait déjà la séance telle qu'une montre la suit, pour Garmin et COROS
/// le jour où leur accès arrive. Ce fichier l'écrit au format de WorkoutKit (iOS 17), et la fiche
/// de la séance la présente avec l'aperçu d'Apple (`workoutPreview`), qui sait l'ajouter à l'app
/// Exercice de la montre. Aucune autorisation à demander : c'est elle qui choisit de l'envoyer.
///
/// # La traduction
///
/// - Le premier pas, s'il est un échauffement, devient l'échauffement de WorkoutKit ; le dernier,
///   s'il est un retour au calme, son retour au calme.
/// - Une répétition devient un bloc répété ; un pas seul, un bloc d'une itération.
/// - Effort et allure continue sont du travail (`.work`) ; récupération, ou un échauffement au
///   milieu, de la récupération (`.recovery`).
/// - La fourchette d'allure devient une alerte de vitesse (`SpeedRangeAlert`) : 1 000 m divisés
///   par les secondes au kilomètre, la borne lente en bas, la rapide en haut.
enum SeanceSurLAppleWatch {

    /// `id` doit rester le même d'un dessin à l'autre : l'aperçu d'Apple reçoit le plan à chaque
    /// passe du `body`, et un identifiant neuf à chaque fois en ferait un autre plan.
    static func plan(_ seance: SeanceStructuree, lieu: HKWorkoutSessionLocationType = .outdoor,
                     id: UUID = UUID()) -> WorkoutPlan? {
        var elements = seance.elements
        var echauffement: WorkoutStep?
        var retourAuCalme: WorkoutStep?
        if case .pas(let premier) = elements.first, premier.intensite == .echauffement {
            echauffement = etape(premier)
            elements.removeFirst()
        }
        if case .pas(let dernier) = elements.last, dernier.intensite == .retourAuCalme {
            retourAuCalme = etape(dernier)
            elements.removeLast()
        }
        let blocs: [IntervalBlock] = elements.map { element in
            switch element {
            case .pas(let pas):
                return IntervalBlock(steps: [intervalle(pas)], iterations: 1)
            case .repetition(let fois, let pas):
                return IntervalBlock(steps: pas.map(intervalle), iterations: max(1, fois))
            }
        }
        guard !blocs.isEmpty else { return nil }
        let seanceWK = CustomWorkout(activity: .running, location: lieu, displayName: seance.nom,
                                     warmup: echauffement, blocks: blocs, cooldown: retourAuCalme)
        return WorkoutPlan(.custom(seanceWK), id: id)
    }

    static func but(_ duree: SeanceStructuree.Duree) -> WorkoutGoal {
        switch duree {
        case .temps(let secondes): return .time(Double(secondes), .seconds)
        case .distance(let metres): return .distance(Double(metres), .meters)
        }
    }

    /// La fourchette en mètres par seconde : la borne LENTE (plus de secondes au km) donne la
    /// vitesse basse. Nil pour une fourchette absurde (bornes nulles ou inversées).
    static func vitesses(_ f: SeanceStructuree.Fourchette) -> ClosedRange<Double>? {
        guard f.rapide > 0, f.lente >= f.rapide else { return nil }
        return (1_000 / Double(f.lente))...(1_000 / Double(f.rapide))
    }

    private static func alerte(_ f: SeanceStructuree.Fourchette?) -> (any WorkoutAlert)? {
        guard let f, let v = vitesses(f) else { return nil }
        let bas = Measurement(value: v.lowerBound, unit: UnitSpeed.metersPerSecond)
        let haut = Measurement(value: v.upperBound, unit: UnitSpeed.metersPerSecond)
        return SpeedRangeAlert(target: bas...haut, metric: .current)
    }

    private static func etape(_ pas: SeanceStructuree.Pas) -> WorkoutStep {
        WorkoutStep(goal: but(pas.duree), alert: alerte(pas.cible))
    }

    private static func intervalle(_ pas: SeanceStructuree.Pas) -> IntervalStep {
        let role: IntervalStep.Purpose
        switch pas.intensite {
        case .effort, .continu: role = .work
        case .recuperation, .echauffement, .retourAuCalme: role = .recovery
        }
        return IntervalStep(role, step: etape(pas))
    }
}
