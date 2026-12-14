import XCTest
@testable import Haizo

/// La couleur de la phase et le bandeau du kilomètre (deuxième passe). Voir `HZPhaseDuDirect`.
final class CourseEnDirectTests: XCTestCase {

    func testLaPhaseDonneLaCouleur() {
        XCTAssertEqual(HZPhaseDuDirect.de(.rep(2), suitLePlan: true), .effort)
        XCTAssertEqual(HZPhaseDuDirect.de(.recovery(2), suitLePlan: true), .recuperation)
        XCTAssertEqual(HZPhaseDuDirect.de(.warmup, suitLePlan: true), .libre)
        XCTAssertEqual(HZPhaseDuDirect.de(.cooldown, suitLePlan: true), .libre)
        XCTAssertEqual(HZPhaseDuDirect.de(nil, suitLePlan: true), .libre, "une sortie continue reste noire")
        XCTAssertEqual(HZPhaseDuDirect.de(.rep(1), suitLePlan: false), .libre, "pas sur un vélo")
    }

    func testLeKilometreBoucle() throws {
        XCTAssertNil(KilometreBoucle.dernier([]))
        let premier = try XCTUnwrap(KilometreBoucle.dernier([300]))
        XCTAssertEqual(premier.numero, 1)
        XCTAssertFalse(premier.plusRapide, "le premier n'est le plus rapide de rien")

        let plusRapide = try XCTUnwrap(KilometreBoucle.dernier([300, 310, 290]))
        XCTAssertEqual(plusRapide.numero, 3)
        XCTAssertTrue(plusRapide.plusRapide)
        XCTAssertEqual(plusRapide.temps, PaceModel.formatDuration(290))

        XCTAssertFalse(try XCTUnwrap(KilometreBoucle.dernier([300, 290, 295])).plusRapide)
        XCTAssertFalse(try XCTUnwrap(KilometreBoucle.dernier([290, 290])).plusRapide,
                       "égaler n'est pas battre")
    }
}
