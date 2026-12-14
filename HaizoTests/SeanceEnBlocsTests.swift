import XCTest
@testable import Haizo

/// La séance dessinée en blocs (deuxième passe). Voir `SeanceEnBlocs`.
final class SeanceEnBlocsTests: XCTestCase {

    /// 6 × 800 m : échauffement, six efforts séparés par cinq récupérations, retour au calme.
    func testUnFractionneAlterneEffortEtRecuperation() {
        let blocs = SeanceEnBlocs.blocs(dureeMinutes: 52, intervalles: IntervalStructure(reps: 6, repMeters: 800),
                                        allure: "4:00", zone: "Z4", estUnRenforcement: false)
        XCTAssertEqual(blocs.count, 1 + 6 + 5 + 1)
        XCTAssertEqual(blocs.first?.nature, .facile)
        XCTAssertEqual(blocs.last?.nature, .facile)
        XCTAssertEqual(blocs.filter { $0.nature == .effort }.count, 6)
        XCTAssertEqual(blocs.filter { $0.nature == .recuperation }.count, 5)
        // 800 m à 4:00 : 3,2 minutes.
        XCTAssertEqual(blocs[1].minutes, 3.2, accuracy: 0.001)
        // L'effort est plus haut que la récupération, qui est plus haute que le facile.
        XCTAssertGreaterThan(blocs[1].hauteur, blocs[2].hauteur)
        XCTAssertGreaterThan(blocs[2].hauteur, blocs[0].hauteur)
    }

    /// Le retour au calme garde au moins cinq minutes, même quand le travail dépasse la durée.
    func testLeRetourAuCalmeNeDisparaitPas() {
        let blocs = SeanceEnBlocs.blocs(dureeMinutes: 20, intervalles: IntervalStructure(reps: 10, repMeters: 1000),
                                        allure: "5:00", zone: "Z4", estUnRenforcement: false)
        XCTAssertEqual(blocs.last?.minutes ?? 0, SeanceEnBlocs.retourAuCalmeMinimal, accuracy: 0.001)
    }

    /// La récupération déclarée en mètres se court plus lentement que l'effort.
    func testLaRecuperationEnMetres() {
        let blocs = SeanceEnBlocs.blocs(dureeMinutes: 50, intervalles: IntervalStructure(reps: 3, repMeters: 1000, recoveryMeters: 400),
                                        allure: "4:00", zone: "Z4", estUnRenforcement: false)
        // 400 m à 4:00 ralenti d'un tiers : 1,6 × 4/3 minutes.
        XCTAssertEqual(blocs[2].minutes, 0.4 * 4 * 4 / 3, accuracy: 0.001)
    }

    func testUnFootingEstUnSeulBlocFacile() {
        let blocs = SeanceEnBlocs.blocs(dureeMinutes: 45, intervalles: nil, allure: "5:40", zone: "Z2",
                                        estUnRenforcement: false)
        XCTAssertEqual(blocs, [SeanceEnBlocs.Bloc(nature: .facile, minutes: 45, hauteur: SeanceEnBlocs.hauteur(.facile))])
    }

    func testUnTempoGardeSesBords() {
        let blocs = SeanceEnBlocs.blocs(dureeMinutes: 50, intervalles: nil, allure: "4:30", zone: "Z3",
                                        estUnRenforcement: false)
        XCTAssertEqual(blocs.map(\.nature), [.facile, .soutenu, .facile])
        XCTAssertEqual(blocs.reduce(0) { $0 + $1.minutes }, 50, accuracy: 0.001)
    }

    func testRienADessiner() {
        XCTAssertTrue(SeanceEnBlocs.blocs(dureeMinutes: 0, intervalles: nil, allure: "", zone: "", estUnRenforcement: false).isEmpty)
        XCTAssertTrue(SeanceEnBlocs.blocs(dureeMinutes: 50, intervalles: nil, allure: "", zone: "", estUnRenforcement: true).isEmpty)
    }
}
