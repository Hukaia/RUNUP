import XCTest
import SwiftUI
import UIKit
@testable import Haizo

/// L'IDENTITÉ D'UNE DISCIPLINE (chantier « plus stylée », 14 décembre) : une course prend la couleur
/// de sa discipline, jamais celle de son rang dans la rangée.
final class HZDisciplineTests: XCTestCase {

    func testChaqueDisciplineDuCalendrierASonIdentite() {
        XCTAssertEqual(HZDiscipline(discipline: "run"), .route)
        XCTAssertEqual(HZDiscipline(discipline: "trail"), .trail)
        XCTAssertEqual(HZDiscipline(discipline: "triathlon"), .triathlon)
        XCTAssertEqual(HZDiscipline(discipline: "hyrox"), .hyrox)
        // Le duathlon et une valeur inconnue se courent sur le bitume.
        XCTAssertEqual(HZDiscipline(discipline: "duathlon"), .route)
        XCTAssertEqual(HZDiscipline(discipline: "inconnue"), .route)
    }

    func testLesQuatreFondsSontDistincts() {
        let fonds = HZDiscipline.allCases.map { UIColor($0.fond) }
        for (i, a) in fonds.enumerated() {
            for b in fonds[(i + 1)...] { XCTAssertNotEqual(a, b) }
        }
        XCTAssertEqual(HZDiscipline.bandesDuTriathlon.count, 3, "l'eau, la route, la course")
    }

    /// UN HYROX SANS DISTANCE S'AFFICHE « 8+8 », huit kilomètres et huit stations, et non le mot
    /// « Hyrox » qui répétait le nom écrit dessous.
    func testUnHyroxSansDistanceAfficheSonFormat() throws {
        let champs: [String: Any] = ["id": "h", "name": "HYROX Lyon", "raceDate": "2027-05-12", "discipline": "hyrox"]
        let course = try JSONDecoder().decode(RaceEvent.self, from: JSONSerialization.data(withJSONObject: champs))
        XCTAssertEqual(course.grandeEtiquette, "8+8")
    }
}
