import XCTest
@testable import Haizo

/// CE QUE LE COACH SAIT DE TES DEUX DERNIÈRES SEMAINES : le strict nécessaire, et rien au-delà.
final class DernieresSortiesTests: XCTestCase {

    private var calendrier: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }

    private func date(_ jour: Int, _ heure: Int = 18) -> Date {
        calendrier.date(from: DateComponents(year: 2026, month: 12, day: jour, hour: heure))!
    }

    private func sortie(_ jour: Int, km: Double = 8.24, secondes: Int = 2_700,
                        discipline: Discipline = .run) -> DernieresSorties.Sortie {
        .init(date: date(jour), discipline: discipline, distanceKm: km, secondes: secondes)
    }

    func testUneSortieDitSonJourSaDistanceEtSaDuree() {
        let texte = DernieresSorties.resume([sortie(5)], severitesDesRessentis: [], maintenant: date(6, 9),
                                            calendrier: calendrier)
        XCTAssertTrue(texte.contains("5 déc."))
        XCTAssertTrue(texte.contains("course, 8,2 km en 45 min"))
    }

    func testUneSortieDeQuinzeJoursEstOubliee() {
        let ancienne = DernieresSorties.Sortie(date: calendrier.date(byAdding: .day, value: -15, to: date(6, 9))!,
                                               discipline: .bike, distanceKm: 42, secondes: 5_400)
        let texte = DernieresSorties.resume([ancienne], severitesDesRessentis: [], maintenant: date(6, 9),
                                            calendrier: calendrier)
        XCTAssertFalse(texte.contains("42"))
        XCTAssertTrue(texte.contains("Aucune sortie enregistrée"))
    }

    func testDixSortiesAuPlus() {
        let douze = (1...6).flatMap { [sortie($0, km: Double($0)), sortie($0, km: Double($0) + 0.5)] }
        let texte = DernieresSorties.resume(douze, severitesDesRessentis: [], maintenant: date(6, 23),
                                            calendrier: calendrier)
        XCTAssertEqual(texte.components(separatedBy: " ; ").count, DernieresSorties.maximum)
        XCTAssertFalse(texte.contains("1,0 km"), "la plus ancienne tombe en premier")
    }

    func testUneNageSansDistanceNeDitPasZeroKilometre() {
        let texte = DernieresSorties.resume([sortie(5, km: 0, secondes: 1_800, discipline: .swim)],
                                            severitesDesRessentis: [], maintenant: date(6, 9),
                                            calendrier: calendrier)
        XCTAssertTrue(texte.contains("nage, 30 min"))
        XCTAssertFalse(texte.contains("0,0 km"))
    }

    func testLesRessentisDansLOrdre() {
        let texte = DernieresSorties.resume([], severitesDesRessentis: [0, 1, 3], maintenant: date(6, 9),
                                            calendrier: calendrier)
        XCTAssertTrue(texte.contains("facile, juste bien, trop dur"))
    }

    func testNiHeureNiCoeurNiTrace() {
        let texte = DernieresSorties.resume([sortie(5)], severitesDesRessentis: [2], maintenant: date(6, 9),
                                            calendrier: calendrier)
        XCTAssertFalse(texte.contains("18:00") || texte.contains("18 h"), "l'heure ne part pas")
        XCTAssertFalse(texte.lowercased().contains("bpm"))
        XCTAssertFalse(texte.lowercased().contains("kcal"))
    }
}
