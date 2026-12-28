import XCTest
@testable import Haizo

/// MA COURSE HYROX (28 décembre 2026) : la saisie des temps officiels et leur analyse.
final class MaCourseHyroxTests: XCTestCase {

    func testUnTempsSeLitEnMinutesSecondes() {
        XCTAssertEqual(ResultatHyrox.lire("4:32"), 272)
        XCTAssertEqual(ResultatHyrox.lire(" 12:05 "), 725)
        XCTAssertEqual(ResultatHyrox.lire("1:04:32"), 3872)
        // Ce qui ne se lit pas ne devient pas un temps : des secondes à 60, un nombre sans deux-points.
        XCTAssertNil(ResultatHyrox.lire("4:72"))
        XCTAssertNil(ResultatHyrox.lire("432"))
        XCTAssertNil(ResultatHyrox.lire("4:3a"))
        XCTAssertNil(ResultatHyrox.lire(""))
    }

    func testUnResultatATToujoursHuitCoursesEtHuitStations() throws {
        let r = ResultatHyrox(date: .now, courses: [300, 310], stations: Array(repeating: 200, count: 12), roxzone: -5)
        XCTAssertEqual(r.courses.count, 8)
        XCTAssertEqual(r.stations.count, 8)
        XCTAssertEqual(r.roxzone, 0)
        let relu = try JSONDecoder().decode(ResultatHyrox.self, from: Data(#"{"courses":[1,2,3]}"#.utf8))
        XCTAssertEqual(relu.courses, [1, 2, 3, 0, 0, 0, 0, 0])
        XCTAssertTrue(ResultatHyrox(date: .now, courses: [], stations: [], roxzone: 0).estVide)
    }

    /// Calculée à la main, sans objectif, division Femmes (médianes de Paris 2025) :
    /// une course vise 2863 / 8 = 358 s, le SkiErg 295 s, le sled push 223 s, la Roxzone 436 s.
    func testLAnalyseTrouveLesPertesEtLaStationEnRetard() {
        var stations = Array(repeating: 0, count: 8)
        stations[ProgrammeHyrox.Station.skiErg.rawValue] = 400      // +105 s, 36 %
        stations[ProgrammeHyrox.Station.sledPush.rawValue] = 230    // +7 s : sous le seuil
        let r = ResultatHyrox(date: .now, courses: Array(repeating: 360, count: 8), stations: stations, roxzone: 520)
        let a = AnalyseHyrox.pour(r, division: .femmes, objectifSecondes: nil)

        XCTAssertEqual(a.lignes.first?.cible, 358)
        XCTAssertEqual(a.lignes.first { $0.libelle == ProgrammeHyrox.Station.skiErg.nom }?.cible, 295)
        XCTAssertEqual(a.lignes.last?.cible, 436)
        XCTAssertEqual(a.total, 8 * 360 + 400 + 230 + 520)
        XCTAssertEqual(a.pertes.map(\.secondes), [105, 84, 16], "SkiErg, transitions, puis la course")
        XCTAssertEqual(a.stationEnRetard, .skiErg)
        XCTAssertTrue(a.transitionsADerape)
        XCTAssertEqual(a.ajustement(semaine: 12), AjustementHyrox(semaine: 12, transitions: true,
                                                                  stationARenforcer: ProgrammeHyrox.Station.skiErg.rawValue))
    }

    /// Le témoin : à la cible partout, rien à dire et rien à renforcer.
    func testUneCourseALaCibleNeDeclencheRien() {
        var stations = Array(repeating: 0, count: 8)
        stations[ProgrammeHyrox.Station.skiErg.rawValue] = 295
        let r = ResultatHyrox(date: .now, courses: Array(repeating: 358, count: 8), stations: stations, roxzone: 436)
        let a = AnalyseHyrox.pour(r, division: .femmes, objectifSecondes: nil)
        XCTAssertTrue(a.pertes.isEmpty)
        XCTAssertNil(a.stationEnRetard)
        XCTAssertFalse(a.transitionsADerape)
    }
}
