import XCTest
@testable import Haizo

/// La cohorte d'une course, côté app : le classement de la semaine, la jauge, et quand envoyer ma
/// semaine. Le serveur a son propre banc, sur une vraie base (tests/cohorte.test.js).
final class CohorteTests: XCTestCase {

    private func coureur(_ id: String, _ nom: String, _ semaine: SemaineDeCohorte?) -> RaceRunner {
        RaceRunner(id: id, name: nom, lastName: nil, username: nil, avatarUrl: nil, avatarBase64: nil,
                   isPrivate: false, followStatus: nil, targetChrono: nil, targetPaceSecPerKm: nil,
                   lookingForPartner: false, km4Weeks: nil, runs4Weeks: nil, week: semaine)
    }

    private func page(_ coureurs: [RaceRunner]) -> RacePage {
        RacePage(race: RaceEvent(id: "1", name: "Marathon de Paris", city: nil, raceDate: "2027-04-04",
                                 distanceKm: 42.195, elevationGainM: nil, discipline: "run",
                                 website: nil, followerCount: nil),
                 me: nil, runners: coureurs, posts: [], cohort: nil)
    }

    func testLeClassementSeLitEnPartFaiteEtPasEnVolume() {
        let p = page([
            coureur("a", "Ana", SemaineDeCohorte(prevues: 6, faites: 5)),
            coureur("b", "Bea", SemaineDeCohorte(prevues: 3, faites: 3)),
            coureur("c", "Cle", nil),
            coureur("d", "Dan", SemaineDeCohorte(prevues: 4, faites: 3)),
            coureur("e", "Eve", SemaineDeCohorte(prevues: 0, faites: 0)),
        ])
        // 3 sur 3 devant 5 sur 6 : la part faite d'abord, pas le nombre de séances.
        XCTAssertEqual(p.classementDeLaSemaine.map(\.id), ["b", "a", "d"])
    }

    func testQuiNePartagePasNEstPasDernierIlNEstPasLa() {
        let p = page([coureur("c", "Cle", nil), coureur("e", "Eve", SemaineDeCohorte(prevues: 0, faites: 0))])
        XCTAssertTrue(p.classementDeLaSemaine.isEmpty)
    }

    func testAEgaliteLesSeancesFaitesPuisLeNom() {
        let p = page([
            coureur("z", "Zoé", SemaineDeCohorte(prevues: 2, faites: 2)),
            coureur("y", "Yan", SemaineDeCohorte(prevues: 4, faites: 4)),
            coureur("x", "Ali", SemaineDeCohorte(prevues: 2, faites: 2)),
        ])
        XCTAssertEqual(p.classementDeLaSemaine.map(\.id), ["y", "x", "z"])
    }

    func testLaJaugeNeDepassePasLeTout() {
        XCTAssertEqual(SemaineDeCohorte(prevues: 3, faites: 4).part, 1)
        XCTAssertTrue(SemaineDeCohorte(prevues: 3, faites: 4).toutFait)
        XCTAssertEqual(SemaineDeCohorte(prevues: 4, faites: 1).part, 0.25)
        XCTAssertEqual(SemaineDeCohorte(prevues: 0, faites: 0).part, 0)
        XCTAssertFalse(SemaineDeCohorte(prevues: 0, faites: 0).toutFait, "0 sur 0 n'est pas « tout fait »")
    }

    func testLaSemaineNEstEnvoyeeQueQuandElleChange() {
        let cle = "2026-12-14|4|2"
        XCTAssertTrue(SemaineALaCohorte.aEnvoyer(prevues: 4, faites: 2, cle: cle, dejaEnvoyee: nil,
                                                 forcer: false, programmeEnCours: true))
        XCTAssertFalse(SemaineALaCohorte.aEnvoyer(prevues: 4, faites: 2, cle: cle, dejaEnvoyee: cle,
                                                  forcer: false, programmeEnCours: true))
        XCTAssertTrue(SemaineALaCohorte.aEnvoyer(prevues: 4, faites: 2, cle: cle, dejaEnvoyee: cle,
                                                 forcer: true, programmeEnCours: true),
                      "le partage vient d'être coché : cette course ne l'a jamais reçue")
        XCTAssertFalse(SemaineALaCohorte.aEnvoyer(prevues: 0, faites: 0, cle: "2026-12-14|0|0", dejaEnvoyee: nil,
                                                  forcer: true, programmeEnCours: true), "0 sur 0 n'est pas une semaine")
        XCTAssertFalse(SemaineALaCohorte.aEnvoyer(prevues: 4, faites: 2, cle: cle, dejaEnvoyee: nil,
                                                  forcer: true, programmeEnCours: false))
    }

    func testLeLundiPartEnJourDuCalendrierDeLAppareil() throws {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = try XCTUnwrap(TimeZone(identifier: "Pacific/Auckland"))
        // Lundi 14 décembre, 0 h 30 à Auckland : encore dimanche 13 en UTC. C'est le 14 qui part.
        let date = try XCTUnwrap(calendrier.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 0, minute: 30)))
        XCTAssertEqual(ClubService.jourISO(date, calendrier: calendrier), "2026-12-14")
        XCTAssertEqual(SemaineALaCohorte.cle(lundi: date, prevues: 4, faites: 2).hasSuffix("|4|2"), true)
    }
}
