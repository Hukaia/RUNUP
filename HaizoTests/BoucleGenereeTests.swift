import XCTest
@testable import Haizo

/// LA BOUCLE GÉNÉRÉE (28 décembre 2026) : la géométrie de `BoucleGeneree`. Les rues, elles,
/// viennent d'Apple Plans et ne se testent que sur un iPhone.
final class BoucleGenereeTests: XCTestCase {

    private let depart = (lat: 48.8566, lng: 2.3522)

    private func metres(_ a: (lat: Double, lng: Double), _ b: (lat: Double, lng: Double)) -> Double {
        GuidageDItineraire.metres(.init(lat: a.lat, lng: a.lng), .init(lat: b.lat, lng: b.lng))
    }

    func testUnPointDecaleEstALaBonneDistanceEtAuBonCap() {
        let nord = BoucleGeneree.decaler(depart, metres: 1_000, cap: 0)
        XCTAssertEqual(metres(depart, nord), 1_000, accuracy: 1)
        XCTAssertGreaterThan(nord.lat, depart.lat)
        XCTAssertEqual(nord.lng, depart.lng, accuracy: 1e-9)
        let est = BoucleGeneree.decaler(depart, metres: 1_000, cap: 90)
        XCTAssertGreaterThan(est.lng, depart.lng)
    }

    /// Le départ et les deux points de passage forment un triangle équilatéral de côté `rayon`.
    func testLesPointsDePassageFormentUnTriangleEquilateral() {
        let r = BoucleGeneree.rayon(distanceKm: 8)
        let p = BoucleGeneree.pointsDePassage(depart: depart, rayon: r, cap: 30)
        XCTAssertEqual(p.count, 2)
        XCTAssertEqual(metres(depart, p[0]), r, accuracy: 2)
        XCTAssertEqual(metres(depart, p[1]), r, accuracy: 2)
        XCTAssertEqual(metres(p[0], p[1]), r, accuracy: 5)
        // À vol d'oiseau, le tour fait trois côtés : la distance demandée, moins le détour des rues.
        XCTAssertEqual(3 * r * BoucleGeneree.facteurDesRues, 8_000, accuracy: 1)
    }

    func testLeRayonSeCorrigeAProportionEtResteBorne() {
        XCTAssertEqual(BoucleGeneree.rayonCorrige(1_000, obtenuKm: 10, cibleKm: 8), 800, accuracy: 0.001)
        XCTAssertEqual(BoucleGeneree.rayonCorrige(1_000, obtenuKm: 2, cibleKm: 8), 2_000, accuracy: 0.001)
        XCTAssertEqual(BoucleGeneree.rayonCorrige(1_000, obtenuKm: 40, cibleKm: 8), 500, accuracy: 0.001)
        XCTAssertEqual(BoucleGeneree.rayonCorrige(1_000, obtenuKm: 0, cibleKm: 8), 1_000)
    }

    func testUneBoucleAQuinzePourCentPresEstAcceptee() {
        XCTAssertTrue(BoucleGeneree.estAcceptable(obtenuKm: 9.1, cibleKm: 8))
        XCTAssertFalse(BoucleGeneree.estAcceptable(obtenuKm: 9.3, cibleKm: 8))
        XCTAssertFalse(BoucleGeneree.estAcceptable(obtenuKm: 5, cibleKm: 0))
    }

    func testCinqCapsDifferents() {
        XCTAssertEqual(Set(BoucleGeneree.caps).count, 5)
    }
}
