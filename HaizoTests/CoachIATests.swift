import XCTest
@testable import Haizo

/// LE COACH DIT QU'IL EST UNE IA, ET DEMANDE L'ACCORD (chantier 9 du check-up).
final class CoachIATests: XCTestCase {

    private let suite = "CoachIATests.accord"

    func testLAccordSeDonneEtSeRetire() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        XCTAssertFalse(AccordDuCoach.estDonne(defaults), "rien n'est coché d'avance")
        AccordDuCoach.donner(defaults)
        XCTAssertTrue(AccordDuCoach.estDonne(defaults))
        AccordDuCoach.retirer(defaults)
        XCTAssertFalse(AccordDuCoach.estDonne(defaults))
        defaults.removePersistentDomain(forName: suite)
    }

    /// Un accord de la version 1 ne couvre pas les sorties : il ne vaut plus, et il est reconnu
    /// pour dire ce qui a changé. Le redonner efface l'ancien.
    func testLAccordDeLaVersion1NeCouvrePasLesSorties() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defaults.set(Date(), forKey: AccordDuCoach.cleDeLaVersionPrecedente)
        XCTAssertFalse(AccordDuCoach.estDonne(defaults))
        XCTAssertTrue(AccordDuCoach.aAccepteLaVersionPrecedente(defaults))
        AccordDuCoach.donner(defaults)
        XCTAssertTrue(AccordDuCoach.estDonne(defaults))
        XCTAssertFalse(AccordDuCoach.aAccepteLaVersionPrecedente(defaults))
        XCTAssertNil(defaults.object(forKey: AccordDuCoach.cleDeLaVersionPrecedente))
        defaults.removePersistentDomain(forName: suite)
    }

    func testLeTexteNommeAnthropicEtDitCeQuiPart() {
        let texte = AccordDuCoach.ceQuiPart
        XCTAssertTrue(texte.contains("Anthropic"))
        XCTAssertFalse(AccordDuCoach.titre.isEmpty)
    }

    /// Le garde le plus important : sans accord, l'appel s'arrête AVANT le réseau, quel que soit
    /// l'écran qui le demande.
    @MainActor
    func testRienNePartSansAccord() async {
        let avant = UserDefaults.standard.object(forKey: AccordDuCoach.cle)
        AccordDuCoach.retirer()
        defer { if let avant { UserDefaults.standard.set(avant, forKey: AccordDuCoach.cle) } }

        do {
            _ = try await CoachService.send(history: [], profile: UserProfile(name: "Test"))
            XCTFail("un message est parti sans accord")
        } catch CoachServiceError.sansAccord {
            // attendu
        } catch {
            XCTFail("autre erreur que l'absence d'accord : \(error)")
        }
    }
}
