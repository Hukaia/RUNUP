import XCTest
import WorkoutKit
@testable import Haizo

/// LA SÉANCE SUR L'APPLE WATCH (28 décembre 2026). La traduction est en tête de
/// `SeanceSurLAppleWatch`.
final class SeanceSurLAppleWatchTests: XCTestCase {

    private func fractionne() -> SeanceStructuree {
        let effort = SeanceStructuree.Pas(intensite: .effort, duree: .distance(metres: 800),
                                          cible: .init(rapide: 235, lente: 245))
        let recup = SeanceStructuree.Pas(intensite: .recuperation, duree: .temps(secondes: 90), cible: nil)
        return SeanceStructuree(nom: "6 × 800 m", elements: [
            .pas(.init(intensite: .echauffement, duree: .temps(secondes: 600), cible: nil)),
            .repetition(fois: 5, pas: [effort, recup]),
            .pas(effort),
            .pas(.init(intensite: .retourAuCalme, duree: .temps(secondes: 600), cible: nil)),
        ])
    }

    func testUnFractionneGardeSonEchauffementSesBlocsEtSonRetourAuCalme() throws {
        let plan = try XCTUnwrap(SeanceSurLAppleWatch.plan(fractionne()))
        guard case .custom(let seance) = plan.workout else { return XCTFail("une séance personnalisée") }
        XCTAssertNotNil(seance.warmup)
        XCTAssertNotNil(seance.cooldown)
        XCTAssertEqual(seance.blocks.count, 2)
        XCTAssertEqual(seance.blocks.first?.iterations, 5)
        // Comparé par motif, sans supposer `IntervalStep.Purpose` Equatable.
        let travail = seance.blocks.first?.steps.map { step -> Bool in
            if case .work = step.purpose { return true } else { return false }
        }
        XCTAssertEqual(travail, [true, false])
        XCTAssertEqual(seance.blocks.last?.iterations, 1)
        XCTAssertEqual(seance.displayName, "6 × 800 m")
    }

    /// La borne LENTE donne la vitesse basse : 4:05/km → 4,08 m/s, 3:55/km → 4,26 m/s.
    func testLaFourchetteDAllureDevientUneFourchetteDeVitesse() throws {
        let v = try XCTUnwrap(SeanceSurLAppleWatch.vitesses(.init(rapide: 235, lente: 245)))
        XCTAssertEqual(v.lowerBound, 1_000 / 245, accuracy: 0.0001)
        XCTAssertEqual(v.upperBound, 1_000 / 235, accuracy: 0.0001)
        XCTAssertNil(SeanceSurLAppleWatch.vitesses(.init(rapide: 0, lente: 10)))
        XCTAssertNil(SeanceSurLAppleWatch.vitesses(.init(rapide: 300, lente: 250)))
    }

    func testUneSortieContinueEstUnBlocUnique() throws {
        let continue_ = SeanceStructuree(nom: "Footing", elements: [
            .pas(.init(intensite: .continu, duree: .temps(secondes: 2_400), cible: .init(rapide: 345, lente: 375))),
        ])
        let plan = try XCTUnwrap(SeanceSurLAppleWatch.plan(continue_))
        guard case .custom(let seance) = plan.workout else { return XCTFail("une séance personnalisée") }
        XCTAssertNil(seance.warmup)
        XCTAssertNil(seance.cooldown)
        XCTAssertEqual(seance.blocks.count, 1)
    }

    /// Un échauffement et un retour au calme sans rien entre les deux ne font pas une séance.
    func testSansBlocIlNYAPasDeSeance() {
        let vide = SeanceStructuree(nom: "x", elements: [
            .pas(.init(intensite: .echauffement, duree: .temps(secondes: 600), cible: nil)),
            .pas(.init(intensite: .retourAuCalme, duree: .temps(secondes: 600), cible: nil)),
        ])
        XCTAssertNil(SeanceSurLAppleWatch.plan(vide))
    }
}
