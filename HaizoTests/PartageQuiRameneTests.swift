import XCTest
@testable import Haizo

/// LE PARTAGE QUI RAMÈNE (chantier 10 du check-up) : les liens que l'app partage, et celui
/// qu'elle reconnaît en retour.
final class PartageQuiRameneTests: XCTestCase {

    private let id = "1b2c3d4e-0000-4000-8000-000000000001"

    func testAvecUnCompteLInvitationMeneASonProfil() {
        XCTAssertTrue(Liens.invitation(userId: id).contains("https://\(Liens.domaine)/u/\(id)"))
    }

    func testSansCompteLInvitationMeneALaFicheAppStore() {
        XCTAssertTrue(Liens.invitation(userId: nil).contains("apps.apple.com"))
        XCTAssertTrue(Liens.invitation(userId: "").contains("apps.apple.com"))
    }

    func testLeLienDInvitationEstReconnuEnRetour() throws {
        // Un identifiant en capitales, comme `UUID().uuidString` les écrit, est le même.
        let url = try XCTUnwrap(URL(string: "https://\(Liens.domaine)/u/1B2C3D4E-0000-4000-8000-000000000001"))
        XCTAssertEqual(Liens.invitationDepuis(url), id)
    }

    func testUnAutreLienNEstPasUneInvitation() throws {
        for adresse in ["https://\(Liens.domaine)/club/\(id)",
                        "https://\(Liens.domaine)/u/pas-un-identifiant",
                        "https://exemple.fr/u/\(id)",
                        "https://\(Liens.domaine)/u/\(id)/plus"] {
            XCTAssertNil(Liens.invitationDepuis(try XCTUnwrap(URL(string: adresse))), adresse)
        }
    }

    func testUneSortiePublieeASaPageEtLesAutresLaFiche() throws {
        let clientId = try XCTUnwrap(UUID(uuidString: id))
        XCTAssertEqual(Liens.sortiePartagee(clientId: clientId).absoluteString, "https://\(Liens.domaine)/s/\(id)")
        XCTAssertEqual(Liens.sortiePartagee(clientId: nil).host, "apps.apple.com")
    }

    /// Sans numéro de fournisseur, aucun paramètre de campagne inventé.
    func testSansFournisseurLaFicheResteNue() {
        if Liens.fournisseurDeCampagne == nil {
            XCTAssertEqual(Liens.appStore(campagne: "affiche"), Liens.appStore)
        } else {
            XCTAssertTrue(Liens.appStore(campagne: "affiche").absoluteString.contains("ct=affiche"))
        }
    }
}
