import Foundation
import HealthKit

/// LA SÉANCE D'ENTRAÎNEMENT DE L'IPHONE, POUR LE CARDIO DES ÉCOUTEURS (28 décembre 2026).
///
/// iOS 26 ouvre à l'iPhone les séances d'entraînement de la montre (`HKWorkoutSession`,
/// `HKLiveWorkoutBuilder`). Ouvertes pendant une course, elles recueillent le cardio des écouteurs
/// qui le mesurent — AirPods Pro 3, Powerbeats Pro 2 — et Strava s'en sert depuis l'automne.
///
/// Ici, la séance ne sert qu'à CELA : son cardio part à l'écran et dans la moyenne de la sortie
/// (`LiveRunViewModel`), et elle est abandonnée à l'arrivée (`discardWorkout`), parce que Haizo
/// écrit déjà la sortie dans Santé. La distance, l'allure et le tracé restent ceux du GPS.
///
/// Les délégués reprennent ceux de la montre (`WatchWorkoutManager`), à l'identique.
@available(iOS 26.0, *)
final class SeanceDuTelephone: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    private let store: HKHealthStore
    private let surFrequence: (Int, Date) -> Void
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?

    init(store: HKHealthStore, surFrequence: @escaping (Int, Date) -> Void) {
        self.store = store
        self.surFrequence = surFrequence
    }

    func demarrer(depart: Date) async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .running
        configuration.locationType = .outdoor
        let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        session.delegate = self
        builder.delegate = self
        self.session = session
        self.builder = builder
        session.startActivity(with: depart)
        try await builder.beginCollection(at: depart)
    }

    func arreter() {
        session?.end()
        builder?.discardWorkout()
        session = nil
        builder = nil
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState, date: Date) {}

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {}

    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        guard let cardio = HKObjectType.quantityType(forIdentifier: .heartRate),
              collectedTypes.contains(cardio),
              let mesure = workoutBuilder.statistics(for: cardio)?.mostRecentQuantity() else { return }
        let bpm = mesure.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        guard bpm > 0 else { return }
        let rappel = surFrequence
        Task { @MainActor in rappel(Int(bpm.rounded()), Date()) }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
