import XCTest
@testable import Haizo

/// La course en direct, côté app : quand la sortie s'annonce, ce qui est dit, ce qui est gardé.
/// Le serveur a son propre banc, sur une vraie base (tests/enDirect.test.js).
@MainActor
final class EncouragementsEnDirectTests: XCTestCase {

    func testLaSortieNeSAnnonceQueSiToutEstReuni() {
        XCTAssertTrue(CourseEnDirect.doitSAnnoncer(montrer: true, connecte: true, discipline: .run, demonstration: false))
        XCTAssertTrue(CourseEnDirect.doitSAnnoncer(montrer: true, connecte: true, discipline: .trail, demonstration: false))
        XCTAssertTrue(CourseEnDirect.doitSAnnoncer(montrer: true, connecte: true, discipline: .bike, demonstration: false))
        // Le réglage éteint, c'est le défaut : rien ne part.
        XCTAssertFalse(CourseEnDirect.doitSAnnoncer(montrer: false, connecte: true, discipline: .run, demonstration: false))
        XCTAssertFalse(CourseEnDirect.doitSAnnoncer(montrer: true, connecte: false, discipline: .run, demonstration: false))
        // Dans l'eau, personne n'entend la voix.
        XCTAssertFalse(CourseEnDirect.doitSAnnoncer(montrer: true, connecte: true, discipline: .swim, demonstration: false))
        // Les captures ne parlent pas au serveur.
        XCTAssertFalse(CourseEnDirect.doitSAnnoncer(montrer: true, connecte: true, discipline: .run, demonstration: true))
    }

    func testUnProfilNeufNeMontrePasQuIlCourt() {
        XCTAssertFalse(UserProfile().montrerQuandJeCours)
    }

    func testLaPhraseDiteContientLeNom() {
        let phrase = CourseEnDirect.phrase(pour: "Inès")
        XCTAssertEqual(phrase, String(localized: "\("Inès") t'encourage !"))
        XCTAssertTrue(phrase.contains("Inès"))
    }

    func testLArriveeFaitFoiQuandElleAbouti() {
        XCTAssertEqual(CourseEnDirect.fusion(recus: ["Inès"], fin: ["Camille", "Inès"]), ["Camille", "Inès"])
    }

    func testSansArriveeLesSignauxServentDeRepli() {
        XCTAssertEqual(CourseEnDirect.fusion(recus: ["Inès", "Camille"], fin: nil), ["Inès", "Camille"])
        XCTAssertEqual(CourseEnDirect.fusion(recus: ["Inès"], fin: []), ["Inès"])
        XCTAssertEqual(CourseEnDirect.fusion(recus: [], fin: nil), [])
    }

    func testUnNomNeRevientPasDeuxFois() {
        XCTAssertEqual(CourseEnDirect.fusion(recus: [], fin: ["Inès", "Inès", "Camille"]), ["Inès", "Camille"])
    }

    func testUnReleveNeufNAPersonneQuiLAEncourage() {
        XCTAssertEqual(RunRecord(title: "Footing", distanceKm: 5, durationSeconds: 1_800, avgPace: "6:00",
                                 avgHeartRate: 0, kcal: 300, elevationGainM: 0, splits: []).encouragements, [])
    }
}
