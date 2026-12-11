import XCTest
@testable import Haizo

/// « UNE COURSE POUR TOI » : ce qu'on propose à qui suit un objectif sans date (chantier C du plan
/// pratique). Une course trop proche, trop longue pour son niveau, close ou d'une autre discipline
/// ne doit jamais apparaître : elle donnerait un plan impossible ou une porte fermée.
final class UneCoursePourToiTests: XCTestCase {

    private let maintenant = Date(timeIntervalSince1970: 1_796_000_000) // 6 décembre 2026

    private func jour(dansSemaines semaines: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: maintenant.addingTimeInterval(Double(semaines * 7 + 1) * 86_400))
    }

    private func course(_ id: String, semaines: Int, formats: [Double], discipline: String = "run",
                        statut: String? = nil) throws -> RaceEvent {
        var champs: [String: Any] = ["id": id, "name": "Course \(id)", "raceDate": jour(dansSemaines: semaines),
                                     "discipline": discipline, "distancesKm": formats]
        if let statut { champs["registrationStatus"] = statut }
        return try JSONDecoder().decode(RaceEvent.self, from: JSONSerialization.data(withJSONObject: champs))
    }

    func testDansLaFenetreEtALaPortee() throws {
        let courses = try [
            course("trop-tot", semaines: 3, formats: [10]),
            course("bien", semaines: 8, formats: [5, 10]),
            course("trop-tard", semaines: 20, formats: [10]),
            course("trop-long", semaines: 10, formats: [42.195]),
            course("trail", semaines: 9, formats: [10], discipline: "trail"),
            course("complete", semaines: 9, formats: [10], statut: "complete"),
            course("fermee", semaines: 9, formats: [10], statut: "fermee"),
        ]
        let choisies = UneCoursePourToi.choisir(parmi: courses, niveau: .debutante, maintenant: maintenant)
        XCTAssertEqual(choisies.map(\.id), ["bien"])
    }

    func testLeNiveauOuvreLesDistances() throws {
        let marathon = try course("marathon", semaines: 12, formats: [42.195])
        XCTAssertTrue(UneCoursePourToi.choisir(parmi: [marathon], niveau: .intermediaire, maintenant: maintenant).isEmpty)
        XCTAssertEqual(UneCoursePourToi.choisir(parmi: [marathon], niveau: .confirmee, maintenant: maintenant).count, 1)
    }

    func testLeFormatProposeEstLePlusLongALaPortee() throws {
        let paris = try course("paris", semaines: 10, formats: [5, 10, 21.0975, 42.195])
        XCTAssertEqual(UneCoursePourToi.formatPropose(paris, niveau: .debutante), 10)
        XCTAssertEqual(UneCoursePourToi.formatPropose(paris, niveau: .intermediaire), 21.0975)
        XCTAssertEqual(UneCoursePourToi.formatPropose(paris, niveau: .confirmee), 42.195)
    }

    func testTroisAuPlusLesPlusProches() throws {
        let courses = try (7...12).map { try course("s\($0)", semaines: $0, formats: [10]) }.reversed()
        let choisies = UneCoursePourToi.choisir(parmi: Array(courses), niveau: .debutante, maintenant: maintenant)
        XCTAssertEqual(choisies.map(\.id), ["s7", "s8", "s9"])
    }

    func testSeulementPourUnObjectifSansDate() {
        XCTAssertTrue(UneCoursePourToi.concerne(.progress))
        XCTAssertTrue(UneCoursePourToi.concerne(.weight))
        XCTAssertFalse(UneCoursePourToi.concerne(.race))
        XCTAssertFalse(UneCoursePourToi.concerne(.hyrox))
    }

    func testPasMaintenantDureTrenteJours() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "UneCoursePourToiTests"))
        defaults.removePersistentDomain(forName: "UneCoursePourToiTests")
        XCTAssertFalse(UneCoursePourToi.estMasquee(defaults, maintenant: maintenant))
        UneCoursePourToi.masquer(defaults, maintenant: maintenant)
        XCTAssertTrue(UneCoursePourToi.estMasquee(defaults, maintenant: maintenant.addingTimeInterval(29 * 86_400)))
        XCTAssertFalse(UneCoursePourToi.estMasquee(defaults, maintenant: maintenant.addingTimeInterval(31 * 86_400)))
        defaults.removePersistentDomain(forName: "UneCoursePourToiTests")
    }
}
