import XCTest
@testable import Haizo

/// Les dix minutes d'un jour de repos. Voir `DixMinutesDuRepos`.
final class DixMinutesDuReposTests: XCTestCase {

    func testChaqueObjectifASonProgramme() {
        XCTAssertEqual(DixMinutesDuRepos.programme(pour: .ultraTrail), .trail)
        XCTAssertEqual(DixMinutesDuRepos.programme(pour: .triathlon), .triathlon)
        XCTAssertEqual(DixMinutesDuRepos.programme(pour: .hyrox), .hyrox)
        // Le duathlon ne nage pas : il prend le programme de la course, pas celui des épaules.
        XCTAssertEqual(DixMinutesDuRepos.programme(pour: .duathlon), .course)
        for objectif in [GoalType.race, .progress, .restart, .weight, .health] {
            XCTAssertEqual(DixMinutesDuRepos.programme(pour: objectif), .course, "\(objectif)")
        }
    }

    /// Cinq mouvements, tous dosés : c'est ce qui tient dans dix minutes.
    func testChaqueProgrammeACinqMouvementsDoses() {
        for programme in [DixMinutesDuRepos.Programme.course, .trail, .triathlon, .hyrox] {
            let mouvements = DixMinutesDuRepos.mouvements(programme)
            XCTAssertEqual(mouvements.count, 5, "\(programme)")
            XCTAssertTrue(mouvements.allSatisfy { !$0.nom.isEmpty && !$0.dose.isEmpty }, "\(programme)")
            XCTAssertEqual(Set(mouvements.map(\.nom)).count, 5, "pas deux fois le même mouvement")
        }
    }

    /// Un jour de repos d'un plan en cours, et jamais la veille de la course.
    func testQuandEllesSeProposent() {
        XCTAssertTrue(DixMinutesDuRepos.seProposent(phase: .active, jourDeRepos: true, demainEstLaCourse: false))
        XCTAssertFalse(DixMinutesDuRepos.seProposent(phase: .active, jourDeRepos: false, demainEstLaCourse: false))
        XCTAssertFalse(DixMinutesDuRepos.seProposent(phase: .active, jourDeRepos: true, demainEstLaCourse: true),
                       "pas de courbatures au départ")
        XCTAssertFalse(DixMinutesDuRepos.seProposent(phase: .recovery, jourDeRepos: true, demainEstLaCourse: false))
        XCTAssertFalse(DixMinutesDuRepos.seProposent(phase: .freerun, jourDeRepos: true, demainEstLaCourse: false))
    }

    /// La coche ne vaut que pour son jour.
    func testLaCocheNeVautQuePourSonJour() throws {
        let suite = "DixMinutesDuReposTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let maintenant = Date()
        XCTAssertFalse(DixMinutesDuRepos.faitesAujourdhui(maintenant: maintenant, defaults: defaults))
        DixMinutesDuRepos.noterFaites(maintenant: maintenant, defaults: defaults)
        XCTAssertTrue(DixMinutesDuRepos.faitesAujourdhui(maintenant: maintenant, defaults: defaults))
        let demain = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: maintenant))
        XCTAssertFalse(DixMinutesDuRepos.faitesAujourdhui(maintenant: demain, defaults: defaults))
    }
}
