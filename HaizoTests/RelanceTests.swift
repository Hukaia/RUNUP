import XCTest
@testable import Haizo

/// « ÇA FAIT UN MOMENT » SE COMPTE DEPUIS LA DERNIÈRE SORTIE (check-up, ligne « Notifications »).
/// Elle se comptait depuis la dernière ouverture de l'app.
final class RelanceTests: XCTestCase {

    private var calendrier: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }

    /// Décembre 2026 : le 6 est un dimanche.
    private func date(_ jour: Int, _ heure: Int, _ minute: Int = 0) -> Date {
        calendrier.date(from: DateComponents(year: 2026, month: 12, day: jour, hour: heure, minute: minute))!
    }

    private func relance(apres sortie: Date?, maintenant: Date) -> Date {
        NotificationService.dateDeLaRelance(derniereSortie: sortie, maintenant: maintenant, calendrier: calendrier)
    }

    func testTroisJoursApresLaDerniereSortie() {
        XCTAssertEqual(relance(apres: date(6, 18), maintenant: date(7, 9)), date(9, 18),
                       "ouvrir l'app le lendemain ne repousse rien : la sortie est le repère")
    }

    func testOuvrirLAppChaqueJourNeLaRepoussePlus() {
        let sortie = date(6, 18)
        XCTAssertEqual(relance(apres: sortie, maintenant: date(7, 9)), relance(apres: sortie, maintenant: date(8, 20)))
    }

    func testDejaPasseeElleTombeLeLendemain() {
        XCTAssertEqual(relance(apres: date(1, 18), maintenant: date(6, 10, 30)), date(7, 10, 30),
                       "cinq jours sans courir et l'app ouverte : demain, pas tout de suite")
    }

    func testSansAucuneSortieTroisJoursApresMaintenant() {
        XCTAssertEqual(relance(apres: nil, maintenant: date(6, 12)), date(9, 12))
    }

    func testJamaisLaNuit() {
        XCTAssertEqual(relance(apres: date(6, 5, 40), maintenant: date(6, 7)), date(9, 8),
                       "une sortie à l'aube relance à 8 h, pas à 5 h 40")
        XCTAssertEqual(relance(apres: date(6, 22, 15), maintenant: date(6, 23)), date(10, 8),
                       "une sortie tard le soir relance le lendemain matin")
    }
}
