import XCTest
@testable import Haizo

/// Les rappels de séance : tous les jours de séance qui restent dans la semaine, à l'heure du
/// créneau déclaré, jamais pour un repos, une séance faite ou une heure passée.
final class RappelsDeSeanceTests: XCTestCase {

    /// Un calendrier fixe : un test qui dépendrait du fuseau de la machine de CI changerait de
    /// résultat la nuit.
    private var calendrier: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
        return c
    }

    /// Mercredi 2 décembre 2026 à l'heure donnée (la semaine commence le lundi 30 novembre).
    private func mercredi(_ heure: Int, _ minute: Int = 0) -> Date {
        calendrier.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: heure, minute: minute))!
    }

    private func seance(_ minutes: Int = 40) -> WorkoutSession {
        WorkoutSession(title: "Footing", subtitle: "", durationMinutes: minutes, pace: "5:30", zone: "Z2")
    }

    /// Lundi fait, mercredi séance, jeudi repos, samedi séance, dimanche séance de 0 minute.
    private var semaine: [PlannedDay] {
        [PlannedDay(weekday: 0, session: seance(), completed: true),
         PlannedDay(weekday: 2, session: seance()),
         PlannedDay(weekday: 3, session: nil),
         PlannedDay(weekday: 5, session: seance()),
         PlannedDay(weekday: 6, session: seance(0))]
    }

    private func jours(_ rappels: [RappelsDeSeance.Rappel]) -> [Int] { rappels.compactMap { $0.quand.day } }

    func testTousLesJoursDeSeanceQuiRestentSontProgrammes() {
        let r = RappelsDeSeance.aProgrammer(semaine: semaine, preference: "evening",
                                            maintenant: mercredi(10), calendrier: calendrier)
        // Mercredi 2 et samedi 5 ; ni le lundi fait, ni le repos, ni la séance vide.
        XCTAssertEqual(jours(r), [2, 5])
        XCTAssertEqual(r.map(\.identifiant), ["haizo.daily-session-reminder.2", "haizo.daily-session-reminder.5"])
        XCTAssertEqual(r.first?.quand.hour, 17)
        XCTAssertEqual(r.first?.quand.minute, 30)
    }

    func testLHeureSuitLeCreneauDeclare() {
        let matin = RappelsDeSeance.aProgrammer(semaine: semaine, preference: "morning",
                                                maintenant: mercredi(5), calendrier: calendrier)
        XCTAssertEqual(matin.first?.quand.hour, 7)
        let midi = RappelsDeSeance.aProgrammer(semaine: semaine, preference: "noon",
                                               maintenant: mercredi(5), calendrier: calendrier)
        XCTAssertEqual(midi.first?.quand.hour, 11)
        XCTAssertEqual(midi.first?.quand.minute, 30)
        // « Ça varie » et une réponse absente prennent le soir.
        for preference in ["varies", nil] {
            let r = RappelsDeSeance.aProgrammer(semaine: semaine, preference: preference,
                                                maintenant: mercredi(5), calendrier: calendrier)
            XCTAssertEqual(r.first?.quand.hour, 17)
        }
    }

    func testUneHeureDejaPasseeNEstPasProgrammee() {
        // Mercredi 10 h pour quelqu'un du matin : le rappel de 7 h est passé, reste samedi.
        let r = RappelsDeSeance.aProgrammer(semaine: semaine, preference: "morning",
                                            maintenant: mercredi(10), calendrier: calendrier)
        XCTAssertEqual(jours(r), [5])
    }

    func testUneSeanceFaiteAujourdhuiNAPlusDeRappel() {
        var s = semaine
        s[1].completed = true
        let r = RappelsDeSeance.aProgrammer(semaine: s, preference: "evening",
                                            maintenant: mercredi(10), calendrier: calendrier)
        XCTAssertEqual(jours(r), [5])
    }

    func testRienAuDelaDuDimanche() {
        let dimanche = calendrier.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 20))!
        let r = RappelsDeSeance.aProgrammer(semaine: semaine, preference: "evening",
                                            maintenant: dimanche, calendrier: calendrier)
        XCTAssertTrue(r.isEmpty)
    }

    func testUneSemaineVideNeDonneRien() {
        XCTAssertTrue(RappelsDeSeance.aProgrammer(semaine: [], preference: "evening",
                                                  maintenant: mercredi(10), calendrier: calendrier).isEmpty)
    }
}
