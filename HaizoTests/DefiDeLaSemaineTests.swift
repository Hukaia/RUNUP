import XCTest
@testable import Haizo

/// LE DÉFI DE LA SEMAINE (chantier D du plan pratique) : ce qu'il dit, et la fête une seule fois.
final class DefiDeLaSemaineTests: XCTestCase {

    func testReleveSeulementQuandToutEstFait() {
        XCTAssertFalse(DefiDeLaSemaine.Etat(faites: 3, prevues: 4).releve)
        XCTAssertTrue(DefiDeLaSemaine.Etat(faites: 4, prevues: 4).releve)
        XCTAssertTrue(DefiDeLaSemaine.Etat(faites: 5, prevues: 4).releve, "une séance de plus ne défait rien")
        XCTAssertFalse(DefiDeLaSemaine.Etat(faites: 0, prevues: 0).releve, "une semaine sans séance n'a pas de défi")
    }

    func testOnDitCeQuiResteJamaisCeQuiManque() {
        XCTAssertEqual(DefiDeLaSemaine.Etat(faites: 1, prevues: 4).reste, 3)
        let phrase = DefiDeLaSemaine.phrase(.init(faites: 1, prevues: 4))
        XCTAssertTrue(phrase.contains("3"), phrase)
        XCTAssertFalse(phrase.lowercased().contains("manqu"), "pas de reproche")
    }

    func testFeteUneSeuleFoisParSemaine() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "DefiDeLaSemaineTests"))
        defaults.removePersistentDomain(forName: "DefiDeLaSemaineTests")
        let semaine = DefiDeLaSemaine.identifiant(semaine: 3, debutDuProgramme: Date(timeIntervalSince1970: 1_790_000_000))
        let releve = DefiDeLaSemaine.Etat(faites: 4, prevues: 4)
        XCTAssertFalse(DefiDeLaSemaine.doitFeter(.init(faites: 2, prevues: 4), semaine: semaine, defaults))
        XCTAssertTrue(DefiDeLaSemaine.doitFeter(releve, semaine: semaine, defaults))
        DefiDeLaSemaine.noterFete(semaine: semaine, defaults)
        XCTAssertFalse(DefiDeLaSemaine.doitFeter(releve, semaine: semaine, defaults))
        let suivante = DefiDeLaSemaine.identifiant(semaine: 4, debutDuProgramme: Date(timeIntervalSince1970: 1_790_000_000))
        XCTAssertTrue(DefiDeLaSemaine.doitFeter(releve, semaine: suivante, defaults))
        defaults.removePersistentDomain(forName: "DefiDeLaSemaineTests")
    }
}
