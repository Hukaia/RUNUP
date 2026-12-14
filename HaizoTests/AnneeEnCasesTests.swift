import XCTest
@testable import Haizo

/// Ton année, jour par jour (deuxième passe). Voir `AnneeEnCases`.
final class AnneeEnCasesTests: XCTestCase {

    private var calendrier: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }

    /// Mercredi 16 décembre 2026, à midi.
    private var mercredi: Date {
        calendrier.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 12))!
    }

    func testCinquanteTroisSemainesDeSeptJours() {
        let cases = AnneeEnCases.cases(activites: [], maintenant: mercredi, calendrier: calendrier)
        XCTAssertEqual(cases.count, 53)
        XCTAssertTrue(cases.allSatisfy { $0.count == 7 })
    }

    /// Aujourd'hui est la dernière colonne ; après lui, plus de case.
    func testLaSemaineEnCoursSArreteAujourdhui() {
        let cases = AnneeEnCases.cases(activites: [(mercredi, 12)], maintenant: mercredi, calendrier: calendrier)
        let derniere = cases[52]
        XCTAssertEqual(derniere[2], 3, "le mercredi, 12 km")
        XCTAssertEqual(derniere[3], AnneeEnCases.horsPeriode, "jeudi n'est pas encore arrivé")
        XCTAssertEqual(derniere[0], 0)
    }

    /// Deux sorties le même jour s'additionnent ; une activité sans distance compte.
    func testLesNiveaux() {
        let lundi = calendrier.date(byAdding: .day, value: -2, to: mercredi)!
        let mardi = calendrier.date(byAdding: .day, value: -1, to: mercredi)!
        let cases = AnneeEnCases.cases(activites: [(lundi, 3), (lundi, 4), (mardi, 0)],
                                       maintenant: mercredi, calendrier: calendrier)
        XCTAssertEqual(cases[52][0], 2, "3 + 4 km")
        XCTAssertEqual(cases[52][1], 1, "un renforcement remplit la case")
        XCTAssertEqual(AnneeEnCases.niveau(km: 0, aBouge: false), 0)
        XCTAssertEqual(AnneeEnCases.niveau(km: 4.9, aBouge: true), 1)
        XCTAssertEqual(AnneeEnCases.niveau(km: 10, aBouge: true), 3)
    }

    /// Une sortie plus ancienne que la grille ne compte pas.
    func testCeQuiDepasseLaGrilleNeComptePas() {
        let ancienne = calendrier.date(byAdding: .day, value: -400, to: mercredi)!
        let cases = AnneeEnCases.cases(activites: [(ancienne, 20)], maintenant: mercredi, calendrier: calendrier)
        XCTAssertFalse(cases.joined().contains { $0 > 0 })
        let debut = AnneeEnCases.debut(maintenant: mercredi, calendrier: calendrier)!
        XCTAssertEqual(calendrier.component(.weekday, from: debut), 2, "la grille commence un lundi")
    }

    func testLesFamillesDeMedailles() {
        XCTAssertEqual(HZMedaille.famille(cle: "streak7"), .regularite)
        XCTAssertEqual(HZMedaille.famille(cle: "firstRun"), .regularite)
        XCTAssertEqual(HZMedaille.famille(cle: "distance250"), .distance)
        XCTAssertEqual(HZMedaille.famille(cle: "marathonDistance"), .distance)
        XCTAssertEqual(HZMedaille.famille(cle: "halfMarathonDistance"), .distance)
        XCTAssertEqual(HZMedaille.famille(cle: "elevation300"), .terrain)
        XCTAssertEqual(HZMedaille.famille(cle: "earlyRun"), .moments)
        XCTAssertEqual(HZMedaille.famille(cle: "nightRun"), .moments)
        XCTAssertEqual(HZMedaille.famille(cle: "interval3"), .vitesse)
    }
}
