import XCTest
@testable import Haizo

/// LES PALIERS DE DISTANCE (chantier C du plan pratique). Un palier fêté à tort (un 4,5 km pris
/// pour un 5 km, un deuxième 10 km pris pour un premier) ôte tout son prix au vrai ; une course
/// proposée de la mauvaise distance, trop proche ou close, mène à une porte fermée.
final class PalierDeDistanceTests: XCTestCase {

    private let maintenant = Date(timeIntervalSince1970: 1_796_000_000) // 6 décembre 2026

    // MARK: Le palier franchi

    func testUnPremier5kmEtUnPremier10km() {
        XCTAssertEqual(PalierDeDistance.franchi(par: 5.02, meilleureAvant: 3.1), .cinq)
        XCTAssertEqual(PalierDeDistance.franchi(par: 10.0, meilleureAvant: 6.2), .dix)
    }

    func testLaToleranceDuGPSEtPasAuDela() {
        // 4,93 km pour un 5 km couru d'un bout à l'autre : le GPS a rogné, le palier compte.
        XCTAssertEqual(PalierDeDistance.franchi(par: 4.93, meilleureAvant: 0), .cinq)
        // 4,85 km : il manque 150 m, ce n'est pas un 5 km.
        XCTAssertNil(PalierDeDistance.franchi(par: 4.85, meilleureAvant: 0))
    }

    func testUnPalierNeSeFeteQuUneFois() {
        XCTAssertNil(PalierDeDistance.franchi(par: 10.4, meilleureAvant: 10.1))
        XCTAssertNil(PalierDeDistance.franchi(par: 8, meilleureAvant: 12))
    }

    func testLePlusHautQuandOnEnFranchitPlusieurs() {
        XCTAssertEqual(PalierDeDistance.franchi(par: 21.2, meilleureAvant: 7), .semi)
        XCTAssertEqual(PalierDeDistance.franchi(par: 42.3, meilleureAvant: 0), .marathon)
    }

    func testLaMarcheSuivante() {
        XCTAssertEqual(PalierDeDistance.cinq.suivant, .dix)
        XCTAssertEqual(PalierDeDistance.dix.suivant, .semi)
        XCTAssertEqual(PalierDeDistance.semi.suivant, .marathon)
        XCTAssertNil(PalierDeDistance.marathon.suivant)
    }

    // MARK: Les courses de la marche suivante

    private func jour(dansSemaines semaines: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: maintenant.addingTimeInterval(Double(semaines * 7 + 1) * 86_400))
    }

    private func course(_ id: String, semaines: Int, formats: [Double], pays: String? = nil,
                        discipline: String = "run", statut: String? = nil) throws -> RaceEvent {
        var champs: [String: Any] = ["id": id, "name": "Course \(id)", "raceDate": jour(dansSemaines: semaines),
                                     "discipline": discipline, "distancesKm": formats]
        if let pays { champs["country"] = pays }
        if let statut { champs["registrationStatus"] = statut }
        return try JSONDecoder().decode(RaceEvent.self, from: JSONSerialization.data(withJSONObject: champs))
    }

    func testApresUn10kmDesSemisDansLaFenetre() throws {
        let courses = try [
            course("semi", semaines: 12, formats: [10, 21.0975]),
            course("trop-tot", semaines: 5, formats: [21.1]),
            course("trop-tard", semaines: 24, formats: [21.1]),
            course("dix-seulement", semaines: 12, formats: [10]),
            course("trail", semaines: 12, formats: [21], discipline: "trail"),
            course("complete", semaines: 12, formats: [21.1], statut: "complete"),
        ]
        let choisies = PalierDeDistance.coursesSuivantes(apres: .dix, parmi: courses, pays: nil, maintenant: maintenant)
        XCTAssertEqual(choisies.map(\.id), ["semi"])
        XCTAssertEqual(PalierDeDistance.formatDeLaSuite(choisies[0], apres: .dix), 21.0975)
    }

    func testUnMarathonDemandeSeizeSemainesAuMoins() throws {
        let courses = try [
            course("dix-semaines", semaines: 10, formats: [42.195]),
            course("vingt-semaines", semaines: 20, formats: [42.195]),
        ]
        let choisies = PalierDeDistance.coursesSuivantes(apres: .semi, parmi: courses, pays: nil, maintenant: maintenant)
        XCTAssertEqual(choisies.map(\.id), ["vingt-semaines"])
    }

    func testChezSoiDAbordPuisLesPlusProches() throws {
        let courses = try [
            course("londres", semaines: 7, formats: [10], pays: "GB"),
            course("lyon", semaines: 11, formats: [10], pays: "FR"),
            course("nantes", semaines: 9, formats: [10], pays: "FR"),
            course("berlin", semaines: 8, formats: [10], pays: "DE"),
        ]
        let choisies = PalierDeDistance.coursesSuivantes(apres: .cinq, parmi: courses, pays: "fr", maintenant: maintenant)
        XCTAssertEqual(choisies.map(\.id), ["nantes", "lyon", "londres"])
    }

    func testRienApresLeMarathon() throws {
        let ultra = try course("ultra", semaines: 20, formats: [80])
        XCTAssertTrue(PalierDeDistance.coursesSuivantes(apres: .marathon, parmi: [ultra], pays: nil, maintenant: maintenant).isEmpty)
    }

    // MARK: La mesure, une fois par sortie

    func testLaMesurePartUneFoisParSortie() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PalierDeDistanceTests"))
        defaults.removePersistentDomain(forName: "PalierDeDistanceTests")
        let sortie = maintenant
        XCTAssertTrue(PalierDeDistance.doitMesurer(sortie, defaults))
        PalierDeDistance.noterLaMesure(sortie, defaults)
        XCTAssertFalse(PalierDeDistance.doitMesurer(sortie, defaults))
        XCTAssertTrue(PalierDeDistance.doitMesurer(sortie.addingTimeInterval(3_600), defaults))
    }

    // MARK: La fête, une fois par sortie

    func testLaFetePartUneFoisParSortie() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PalierDeDistanceTests.fete"))
        defaults.removePersistentDomain(forName: "PalierDeDistanceTests.fete")
        XCTAssertTrue(PalierDeDistance.doitFeter(maintenant, defaults))
        PalierDeDistance.noterLaFete(maintenant, defaults)
        XCTAssertFalse(PalierDeDistance.doitFeter(maintenant, defaults))
        XCTAssertTrue(PalierDeDistance.doitFeter(maintenant.addingTimeInterval(60), defaults))
    }

    /// Chaque palier a son titre court, tous différents ; seul le marathon n'annonce pas de suite.
    func testChaquePalierASonTitreEtSaSuite() {
        XCTAssertEqual(Set(PalierDeDistance.allCases.map(\.titreCourt)).count, 4)
        XCTAssertNotNil(PalierDeDistance.cinq.marcheSuivante)
        XCTAssertNotNil(PalierDeDistance.semi.marcheSuivante)
        XCTAssertNil(PalierDeDistance.marathon.marcheSuivante)
    }
}
