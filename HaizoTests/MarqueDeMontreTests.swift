import XCTest
@testable import Haizo

/// Ta montre (plan des montres, étape 1). Voir `MarqueDeMontre`.
final class MarqueDeMontreTests: XCTestCase {

    /// Sans Apple Santé, rien n'arrive d'une Garmin : la consigne le dit d'abord.
    func testSansSanteLaConsigneLeDitDAbord() {
        let sans = MarqueDeMontre.garmin.consigne(santeConnectee: false)
        let avec = MarqueDeMontre.garmin.consigne(santeConnectee: true)
        XCTAssertTrue(sans.hasPrefix(String(localized: "D'abord, active Apple Santé juste au-dessus.")))
        XCTAssertTrue(sans.hasSuffix(avec))
        XCTAssertNotEqual(sans, avec)
    }

    /// L'Apple Watch et l'iPhone seul n'ont pas besoin de Santé pour qu'une sortie arrive.
    func testLAppleWatchEtLIPhoneNeDependentPasDeSante() {
        XCTAssertEqual(MarqueDeMontre.appleWatch.consigne(santeConnectee: false),
                       MarqueDeMontre.appleWatch.consigne(santeConnectee: true))
        XCTAssertEqual(MarqueDeMontre.aucune.consigne(santeConnectee: false),
                       MarqueDeMontre.aucune.consigne(santeConnectee: true))
    }

    /// Rien n'annonce l'envoi des séances sur la montre tant qu'il ne marche pas.
    func testRienNePrometCeQuiNeMarchePasEncore() {
        for marque in MarqueDeMontre.allCases {
            let consigne = marque.consigne(santeConnectee: true).lowercased()
            XCTAssertFalse(consigne.contains("bientôt"), "\(marque)")
            XCTAssertFalse(consigne.contains("envoyer tes séances"), "\(marque)")
        }
    }

    func testLaMarqueSeRelit() {
        XCTAssertEqual(MarqueDeMontre.depuis("garmin"), .garmin)
        XCTAssertNil(MarqueDeMontre.depuis(nil))
        XCTAssertNil(MarqueDeMontre.depuis("inconnue"))
        XCTAssertEqual(MarqueDeMontre.allCases.map(\.mesure),
                       ["appleWatch", "garmin", "coros", "suunto", "polar", "autre", "aucune"])
    }
}
