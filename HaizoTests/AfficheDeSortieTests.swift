import XCTest
@testable import Haizo

/// Ce qui fait l'affiche d'une sortie. Voir `AfficheDeSortie`.
final class AfficheDeSortieTests: XCTestCase {

    private let paris = TimeZone(identifier: "Europe/Paris")!
    private var calendrier: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = paris
        return c
    }

    private func date(_ heure: Int, minute: Int = 0) -> Date {
        calendrier.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: heure, minute: minute))!
    }

    private func affiche(heure: Int = 10, minute: Int = 41, distanceKm: Double = 12.4, duree: Int = 3771,
                         splits: [String] = ["5:10", "5:02", "4:58"],
                         trace: [(lat: Double, lng: Double)] = [(45.76, 4.83), (45.77, 4.84), (45.75, 4.85)],
                         discipline: Discipline = .run, hyrox: Bool = false, denivele: Int = 0,
                         numero: Int = 84, locale: Locale = Locale(identifier: "fr_FR")) -> AfficheDeSortie {
        AfficheDeSortie.composer(date: date(heure, minute: minute), distanceKm: distanceKm, dureeSecondes: duree,
                                 splits: splits, traceRognee: trace, discipline: discipline, estHyrox: hyrox,
                                 titre: "Sortie longue", deniveleM: denivele, numero: numero,
                                 calendrier: calendrier, locale: locale)
    }

    // MARK: - La teinte

    func testLeMomentSeLitALHeureDuDepart() {
        XCTAssertEqual(AfficheDeSortie.moment(heure: 4), .nuit)
        XCTAssertEqual(AfficheDeSortie.moment(heure: 5), .aube)
        XCTAssertEqual(AfficheDeSortie.moment(heure: 8), .aube)
        XCTAssertEqual(AfficheDeSortie.moment(heure: 9), .jour)
        XCTAssertEqual(AfficheDeSortie.moment(heure: 16), .jour)
        XCTAssertEqual(AfficheDeSortie.moment(heure: 17), .soir)
        XCTAssertEqual(AfficheDeSortie.moment(heure: 20), .soir)
        XCTAssertEqual(AfficheDeSortie.moment(heure: 21), .nuit)
        XCTAssertEqual(AfficheDeSortie.moment(heure: 0), .nuit)
    }

    /// La discipline passe devant le moment ; HYROX passe devant tout.
    func testLaDisciplinePasseDevantLeMoment() {
        XCTAssertEqual(affiche(heure: 7, discipline: .trail).teinte, .trail)
        XCTAssertEqual(affiche(heure: 22, discipline: .bike).teinte, .velo)
        XCTAssertEqual(affiche(heure: 12, discipline: .swim).teinte, .nage)
        XCTAssertEqual(affiche(heure: 7, discipline: .trail, hyrox: true).teinte, .hyrox)
        XCTAssertEqual(affiche(heure: 7).teinte, .aube)
    }

    // MARK: - La composition

    /// Stable pour une même sortie, et les trois compositions existent d'une minute à l'autre.
    func testLaCompositionEstStableEtVarie() {
        XCTAssertEqual(affiche(minute: 41).composition, affiche(minute: 41).composition)
        let vues = Set((0..<3).map { affiche(minute: $0).composition })
        XCTAssertEqual(vues, Set(AfficheDeSortie.Composition.allCases))
    }

    // MARK: - Le grand chiffre

    func testLeGrandChiffre() {
        XCTAssertEqual(affiche(distanceKm: 12.4).nombre, "12,4")
        XCTAssertEqual(affiche(distanceKm: 10.02).nombre, "10", "pas de « 10,0 »")
        XCTAssertEqual(affiche(distanceKm: 12.4, locale: Locale(identifier: "en_US")).nombre, "12.4")
        XCTAssertEqual(affiche(distanceKm: 121.6).nombre, "122", "pas de décimale au-delà de cent")
        XCTAssertEqual(affiche(distanceKm: 12.4).unite, String(localized: "km"))
    }

    /// Sans distance, la durée prend la place, sans unité.
    func testSansDistanceLaDureePrendLaPlace() {
        let courte = affiche(distanceKm: 0, duree: 52 * 60)
        XCTAssertEqual(courte.nombre, String(localized: "\(52) min"))
        XCTAssertNil(courte.unite)
        XCTAssertEqual(affiche(distanceKm: 0, duree: 3720).nombre, "1:02")
    }

    func testLaLigneDitLeDeniveleQuandIlCompte() {
        XCTAssertFalse(affiche(denivele: 20).ligne.contains("D+"))
        XCTAssertEqual(affiche(denivele: 0).ligne.components(separatedBy: " · ").count, 2)
        XCTAssertEqual(affiche(denivele: 1240).ligne.components(separatedBy: " · ").count, 3)
    }

    // MARK: - Les barres

    func testLesBarresSontLesKilometres() {
        let a = affiche(splits: ["5:30", "5:00", "4:30"])
        XCTAssertEqual(a.barres.count, 3)
        XCTAssertEqual(a.barres.firstIndex(of: a.barres.max()!), 2, "le plus rapide est le plus haut")
        XCTAssertTrue(a.barres.allSatisfy { $0 > 0 && $0 <= 1 })
    }

    func testUnUltraNeFaitPasCentTraits() {
        let splits = (0..<100).map { _ in "6:00" }
        XCTAssertLessThanOrEqual(affiche(splits: splits).barres.count, HZAffiche.barresAuPlus)
        XCTAssertTrue(affiche(splits: []).barres.isEmpty)
    }

    // MARK: - Le tracé

    /// Dans le carré unité, centré, proportions gardées, et réduit.
    func testLeTraceTientDansLeCarreEtGardeSesProportions() {
        let points = (0...2000).map { i in (lat: 45.0 + Double(i) * 0.00001, lng: 4.0) } // une ligne nord-sud
        let trace = AfficheDeSortie.traceNormalisee(points)
        XCTAssertLessThanOrEqual(trace.count, 260)
        XCTAssertTrue(trace.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
        // Une ligne verticale reste verticale, et centrée horizontalement.
        XCTAssertTrue(trace.allSatisfy { abs($0.x - 0.5) < 0.0001 })
        XCTAssertEqual(trace.map(\.y).min() ?? -1, 0, accuracy: 0.0001)
        XCTAssertEqual(trace.map(\.y).max() ?? -1, 1, accuracy: 0.0001)
        // Le nord est en haut.
        XCTAssertGreaterThan(trace.first!.y, trace.last!.y)
    }

    func testSansTraceRienNeSeDessine() {
        XCTAssertTrue(AfficheDeSortie.traceNormalisee([]).isEmpty)
        XCTAssertTrue(AfficheDeSortie.traceNormalisee([(45, 4), (45, 4)]).isEmpty, "un point répété n'a pas de forme")
    }

    /// HYROX sans tracé porte ses bandes ; avec un tracé, ou hors HYROX, non.
    func testLesBandesHyrox() {
        XCTAssertTrue(affiche(trace: [], hyrox: true).bandesHyrox)
        XCTAssertFalse(affiche(hyrox: true).bandesHyrox)
        XCTAssertFalse(affiche(trace: []).bandesHyrox)
    }

    func testLeNumeroCommenceAUn() {
        XCTAssertEqual(affiche(numero: 0).numero, 1)
        XCTAssertEqual(affiche(numero: 84).numero, 84)
    }
}
