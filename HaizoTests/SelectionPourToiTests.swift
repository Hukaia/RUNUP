import XCTest
@testable import Haizo

/// « POUR TOI » : quelles courses mettre devant elle, et dans quel ordre (voir `SelectionPourToi`).
final class SelectionPourToiTests: XCTestCase {

    private func course(_ id: String, km: Double?, pays: String? = nil, ville: String? = nil,
                        date: String = "2027-04-04", discipline: String = "run") -> RaceEvent {
        var c = RaceEvent(id: id, name: "Course \(id)", city: ville, raceDate: date,
                          distanceKm: km, elevationGainM: nil, discipline: discipline,
                          website: nil, followerCount: nil)
        c.country = pays
        return c
    }

    func testLesCoursesDeSaDistanceSeTrouventParCategorie() {
        let courses = [course("a", km: 10), course("b", km: 21.0975), course("c", km: 21), course("d", km: 42.195)]
        let semi = SelectionPourToi.aTaDistance(courses, objectifKm: 21.1)
        XCTAssertEqual(semi.map(\.id), ["b", "c"], "21 km et 21,0975 km sont le même semi")
    }

    func testSansObjectifDeDistanceAucuneRangee() {
        let courses = [course("a", km: 10)]
        XCTAssertTrue(SelectionPourToi.aTaDistance(courses, objectifKm: nil).isEmpty)
        XCTAssertTrue(SelectionPourToi.aTaDistance(courses, objectifKm: 0).isEmpty)
    }

    func testSonPaysPasseDevantSansDefaireLOrdreDesDates() {
        let courses = [course("madrid", km: 10, pays: "ES"), course("lyon", km: 10, pays: "FR"),
                       course("rome", km: 10, pays: "IT"), course("paris", km: 10, pays: "FR")]
        let rangee = SelectionPourToi.aVenir(courses, sauf: [], pays: "FR")
        XCTAssertEqual(rangee.map(\.id), ["lyon", "paris", "madrid", "rome"])
    }

    func testSansPaysLOrdreDuServeurEstGarde() {
        let courses = [course("madrid", km: 10, pays: "ES"), course("lyon", km: 10, pays: "FR")]
        XCTAssertEqual(SelectionPourToi.aVenir(courses, sauf: [], pays: nil).map(\.id), ["madrid", "lyon"])
    }

    func testUneCourseDejaMontreeNeRevientPas() {
        let semi = course("semi", km: 21.1)
        let courses = [semi, course("dix", km: 10)]
        XCTAssertEqual(SelectionPourToi.aVenir(courses, sauf: [semi], pays: nil).map(\.id), ["dix"])
    }

    func testUneRangeeEstBornee() {
        let courses = (0..<(SelectionPourToi.coursesParRangee * 2)).map { course("\($0)", km: 10) }
        XCTAssertEqual(SelectionPourToi.aVenir(courses, sauf: [], pays: nil).count, SelectionPourToi.coursesParRangee)
        XCTAssertEqual(SelectionPourToi.aTaDistance(courses, objectifKm: 10).count, SelectionPourToi.coursesParRangee)
    }

    // MARK: - La tuile

    /// « Décembre » au-dessus d'un grand « 10 » se lisait « le 10 décembre » : le jour est écrit.
    func testLaTuilePorteLeJourDeLaCourse() {
        let tuile = course("s", km: 10, date: "2026-12-31").jourDeTuile
        XCTAssertTrue(tuile.contains("31"), tuile)
    }

    func testLaNoteDitQuandEtOu() throws {
        let dansDeuxJours = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 2, to: Date()))
        let composantes = Calendar.current.dateComponents([.year, .month, .day], from: dansDeuxJours)
        let date = String(format: "%04d-%02d-%02d", composantes.year!, composantes.month!, composantes.day!)
        let note = try XCTUnwrap(course("s", km: 10, pays: "ES", ville: "Madrid", date: date).noteDeTuile)
        XCTAssertTrue(note.contains("2"), note)
        XCTAssertTrue(note.hasSuffix("Madrid"), note)
    }

    func testSansVilleLaNotePrendLePays() {
        let note = course("s", km: 10, pays: "ES", date: "2099-01-01").noteDeTuile ?? ""
        XCTAssertTrue(note.hasSuffix(Locale.current.localizedString(forRegionCode: "ES") ?? "ES"), note)
    }

    // MARK: - La boucle annoncée

    /// La forme dessinée sur la carte est fermée : elle part et revient au même point.
    func testLApercuDeLaBoucleEstFerme() throws {
        let apercu = BoucleGeneree.apercu
        XCTAssertEqual(apercu.count, 4)
        let premier = try XCTUnwrap(apercu.first), dernier = try XCTUnwrap(apercu.last)
        XCTAssertEqual(premier.lat, dernier.lat)
        XCTAssertEqual(premier.lng, dernier.lng)
        XCTAssertLessThan(BoucleGeneree.plusCourteKm, BoucleGeneree.plusLongueKm)
    }
}
