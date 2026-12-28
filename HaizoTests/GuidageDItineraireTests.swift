import XCTest
@testable import Haizo

/// SUIVRE UN ITINÉRAIRE (28 décembre 2026). La règle est en tête de `GuidageDItineraire`.
final class GuidageDItineraireTests: XCTestCase {

    private let degresParMetre = 180 / (.pi * 6_371_000.0)
    private let origine = (lat: 45.0, lng: 5.0)

    /// Un point à `nord` mètres au nord et `est` mètres à l'est de l'origine.
    private func point(nord: Double, est: Double) -> (lat: Double, lng: Double) {
        (lat: origine.lat + nord * degresParMetre,
         lng: origine.lng + est * degresParMetre / cos(origine.lat * .pi / 180))
    }

    /// 500 m vers le nord, puis 500 m vers l'est : un seul virage, à droite, à 500 m.
    private func enL(gauche: Bool = false) -> GuidageDItineraire? {
        GuidageDItineraire(coordonnees: [point(nord: 0, est: 0), point(nord: 500, est: 0),
                                         point(nord: 500, est: gauche ? -500 : 500)])
    }

    func testUnParcoursEnLAUnSeulVirageADroite() throws {
        let g = try XCTUnwrap(enL())
        XCTAssertEqual(g.virages.count, 1)
        XCTAssertEqual(try XCTUnwrap(g.virages.first).aMetres, 500, accuracy: 15)
        XCTAssertFalse(try XCTUnwrap(g.virages.first).aGauche)
        XCTAssertEqual(g.longueur, 1_000, accuracy: 15)
        XCTAssertTrue(try XCTUnwrap(enL(gauche: true)).virages.first?.aGauche ?? false)
    }

    /// TÉMOIN : une ligne droite n'a aucun virage.
    func testUneLigneDroiteNAAucunVirage() throws {
        let g = try XCTUnwrap(GuidageDItineraire(coordonnees: [point(nord: 0, est: 0), point(nord: 900, est: 0)]))
        XCTAssertTrue(g.virages.isEmpty)
    }

    func testUnTraceTropCourtNeSeSuitPas() {
        XCTAssertNil(GuidageDItineraire(coordonnees: [point(nord: 0, est: 0), point(nord: 100, est: 0)]))
        XCTAssertNil(GuidageDItineraire(coordonnees: [point(nord: 0, est: 0)]))
    }

    /// En courant le parcours : le virage est annoncé une seule fois, entre 120 et 30 m avant,
    /// puis la fin.
    func testLeVirageEstAnnonceUneFoisPuisLArrivee() throws {
        var g = try XCTUnwrap(enL())
        var annonces: [GuidageDItineraire.Annonce] = []
        for m in stride(from: 0.0, through: 500, by: 5) {
            let p = point(nord: m, est: 0)
            if let a = g.avancer(lat: p.lat, lng: p.lng) { annonces.append(a) }
        }
        for m in stride(from: 5.0, through: 500, by: 5) {
            let p = point(nord: 500, est: m)
            if let a = g.avancer(lat: p.lat, lng: p.lng) { annonces.append(a) }
        }
        XCTAssertEqual(annonces.count, 2, "\(annonces)")
        guard case .virage(let aGauche, let dans) = annonces.first else { return XCTFail("\(annonces)") }
        XCTAssertFalse(aGauche)
        XCTAssertTrue((30...120).contains(dans), "\(dans)")
        XCTAssertEqual(annonces.last, .arrivee)
        XCTAssertEqual(g.restant, 0, accuracy: 15)
    }

    /// Dix secondes à plus de 60 m : « tu t'éloignes », une fois ; revenue, « te revoilà ».
    func testHorsDuParcoursPuisDeRetour() throws {
        var g = try XCTUnwrap(enL())
        _ = g.avancer(lat: point(nord: 100, est: 0).lat, lng: point(nord: 100, est: 0).lng)
        let loin = point(nord: 150, est: 200)
        var annonces: [GuidageDItineraire.Annonce] = []
        // Neuf secondes loin du tracé : rien encore, un écart de GPS ne vaut pas une alerte.
        for _ in 0..<9 {
            if let a = g.avancer(lat: loin.lat, lng: loin.lng) { annonces.append(a) }
        }
        XCTAssertEqual(annonces, [])
        XCTAssertFalse(g.horsParcours)
        for _ in 0..<6 {
            if let a = g.avancer(lat: loin.lat, lng: loin.lng) { annonces.append(a) }
        }
        XCTAssertEqual(annonces, [.horsParcours])
        XCTAssertTrue(g.horsParcours)
        let retour = point(nord: 160, est: 5)
        XCTAssertEqual(g.avancer(lat: retour.lat, lng: retour.lng), .deRetour)
        XCTAssertFalse(g.horsParcours)
        XCTAssertEqual(g.progression, 160, accuracy: 15)
    }

    /// Le rééchantillonnage finit toujours sur la vraie arrivée : à 3 m du dernier pas, elle le
    /// remplace ; à 7 m, elle s'ajoute.
    func testLeReechantillonnageFinitSurLaVraieArrivee() {
        let a = GuidageDItineraire.Point(lat: 45, lng: 5)
        let proche = GuidageDItineraire.Point(lat: 45 + 333 * degresParMetre, lng: 5)
        let r = GuidageDItineraire.reechantillonner([a, proche], pas: 10)
        XCTAssertEqual(r.count, 34)
        XCTAssertEqual(r.last, proche)
        let loin = GuidageDItineraire.Point(lat: 45 + 337 * degresParMetre, lng: 5)
        let r2 = GuidageDItineraire.reechantillonner([a, loin], pas: 10)
        XCTAssertEqual(r2.count, 35)
        XCTAssertEqual(r2.last, loin)
    }
}
