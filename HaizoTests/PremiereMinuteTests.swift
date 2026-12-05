import XCTest
import SwiftData
@testable import Haizo

/// LA PREMIÈRE MINUTE (chantier 4 du check-up) : « ton plan s'adapte » montré avec les vrais
/// chiffres du moteur, et rien qu'il ne fasse pas.
final class PremiereMinuteTests: XCTestCase {

    private var container: ModelContainer!

    override func setUpWithError() throws {
        container = try ModelContainer(for: UserProfile.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    @MainActor
    private func profil(palier: Int, semainesAvantLaCourse: Int = 16) -> UserProfile {
        let p = UserProfile(name: "Test")
        p.goalId = .race
        p.raceDistance = .semi
        p.plusLongueSortie = PlusLongueSortie.de5a10.rawValue
        p.runningDays = [1, 3, 6]
        p.preferredLongRunDay = 6
        p.programStartDate = Date()
        p.raceDate = Calendar.current.date(byAdding: .weekOfYear, value: semainesAvantLaCourse, to: Date())
        p.weekNumber = 1
        p.weekTier = palier
        container.mainContext.insert(p)
        return p
    }

    @MainActor
    private func totalSemaine2(_ p: UserProfile, palier: Int) -> Int {
        AdaptivePlanEngine.generateWeekSessions(weekNumber: 2, tier: palier, profile: p)
            .compactMap(\.session).map(\.durationMinutes).reduce(0, +)
    }

    /// Les trois nombres sont ceux que le moteur produira : un palier de moins, le même, un de plus.
    @MainActor
    func testLApercuDitCeQueLeMoteurFera() throws {
        let p = profil(palier: 3)
        let a = try XCTUnwrap(AdaptivePlanEngine.apercuDuRessenti(p))
        XCTAssertEqual(a.tropDur, totalSemaine2(p, palier: 2))
        XCTAssertEqual(a.commePrevu, totalSemaine2(p, palier: 3))
        XCTAssertEqual(a.bienPasse, totalSemaine2(p, palier: 4))
        XCTAssertLessThan(a.tropDur, a.commePrevu)
        XCTAssertLessThan(a.commePrevu, a.bienPasse)
    }

    /// Au palier le plus bas, « trop dur » ne peut pas descendre plus : la phrase le dit.
    @MainActor
    func testAuPremierPalierTropDurNeDescendPas() throws {
        let a = try XCTUnwrap(AdaptivePlanEngine.apercuDuRessenti(profil(palier: 1)))
        XCTAssertEqual(a.tropDur, a.commePrevu)
        XCTAssertGreaterThan(a.bienPasse, a.commePrevu)
    }

    /// Une semaine suivante en affûtage ignore le palier : aucune adaptation n'aura lieu, donc rien
    /// n'est montré.
    @MainActor
    func testRienNEstMontreQuandLeRessentiNeChangeRien() {
        XCTAssertNil(AdaptivePlanEngine.apercuDuRessenti(profil(palier: 3, semainesAvantLaCourse: 2)))
    }
}
