import XCTest
import SwiftData
@testable import Haizo

/// LE PLAN QUI RECULE ET LE DIT (chantier 6 du check-up).
///
/// La progression suivait le calendrier et le seul ressenti : une semaine sans aucune séance
/// laissait le palier en place, et une reprise après trois semaines d'arrêt repartait à la pleine
/// charge. La série, elle, ne retombait jamais sans une nouvelle course.
final class RepriseDuPlanTests: XCTestCase {

    private var container: ModelContainer!

    override func setUpWithError() throws {
        container = try ModelContainer(for: UserProfile.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    // Un ressenti « facile » sur trois séances : la règle du ressenti seule ferait monter le palier.
    private let facile = (somme: 3, nombre: 3)

    private func transition(palier: Int = 3, prevues: Int, faites: Int, semaines: Int = 1,
                            premiere: Bool = false) -> AdaptivePlanEngine.Transition {
        AdaptivePlanEngine.transitionDeSemaine(palier: palier, sommeRPE: facile.somme, nombreRPE: facile.nombre,
                                               seancesPrevues: prevues, seancesFaites: faites,
                                               semainesEcoulees: semaines, premiereSemaine: premiere)
    }

    // MARK: - La transition, seule

    func testUneSemaineFaiteEtFacileFaitMonter() {
        XCTAssertEqual(transition(prevues: 4, faites: 4), .init(palier: 4, reprise: false))
        XCTAssertEqual(transition(prevues: 4, faites: 2), .init(palier: 4, reprise: false),
                       "la moitié des séances suffit à laisser parler le ressenti")
    }

    func testMoinsDeLaMoitieFaiteNeFaitPasMonter() {
        XCTAssertEqual(transition(prevues: 4, faites: 1), .init(palier: 3, reprise: false))
    }

    func testUneSemaineBlancheReculeEtReprendEnDouceur() {
        XCTAssertEqual(transition(prevues: 4, faites: 0), .init(palier: 2, reprise: true))
    }

    func testPlusieursSemainesDAbsenceReculentEtReprennentEnDouceur() {
        XCTAssertEqual(transition(prevues: 4, faites: 4, semaines: 3), .init(palier: 2, reprise: true))
    }

    /// Qui s'inscrit un dimanche soir sans courir ce jour-là n'a rien arrêté.
    func testLaPremiereSemaineBlancheNeReculePas() {
        XCTAssertEqual(transition(prevues: 1, faites: 0, premiere: true), .init(palier: 3, reprise: false))
    }

    func testLePremierPalierNeDescendPlusBas() {
        XCTAssertEqual(transition(palier: 1, prevues: 4, faites: 0).palier, 1)
    }

    func testUneSemaineSansSeancePrevueSuitLeRessenti() {
        XCTAssertEqual(transition(prevues: 0, faites: 0), .init(palier: 4, reprise: false))
    }

    // MARK: - Le bilan de la semaine

    @MainActor
    private func profil(semaine: Int = 2) -> UserProfile {
        let p = UserProfile(name: "Test")
        p.goalId = .progress
        p.level = .intermediaire
        p.runningDays = [0, 2, 4, 6]
        p.preferredLongRunDay = 6
        p.weekNumber = semaine
        p.weekTier = 3
        p.programPhase = .active
        p.programStartDate = Calendar.current.date(byAdding: .weekOfYear, value: -(semaine - 1), to: .now)
        container.mainContext.insert(p)
        p.weekSessions = AdaptivePlanEngine.generateWeekSessions(weekNumber: semaine, tier: 3, profile: p)
        p.weekStrip = []
        return p
    }

    @MainActor
    private func joursCourus(_ p: UserProfile) -> [Int] {
        p.weekSessions.filter { ($0.session?.durationMinutes ?? 0) > 0 && $0.session?.kind != .rest }.map(\.weekday)
    }

    @MainActor
    func testLeBilanCompteLesSeancesFaitesParLeDebriefOuLaBande() throws {
        let p = profil()
        let jours = joursCourus(p)
        XCTAssertGreaterThanOrEqual(jours.count, 2)
        let premier = try XCTUnwrap(jours.first)
        let second = jours[1]
        p.weekSessions = p.weekSessions.map { j in
            var j = j
            if j.weekday == premier { j.completed = true }
            return j
        }
        p.weekStrip = [DayStatus(weekday: second, letter: "", state: .done)]
        let bilan = AdaptivePlanEngine.bilanDeLaSemaine(p)
        XCTAssertEqual(bilan.prevues, jours.count)
        XCTAssertEqual(bilan.faites, 2)
    }

    @MainActor
    func testLaPremiereSemaineNeComptePasLesJoursDAvantLInscription() throws {
        let p = profil(semaine: 1)
        let jours = joursCourus(p)
        let dernier = try XCTUnwrap(jours.last)
        // Inscription le jour de la dernière séance : celles d'avant n'existaient pas encore.
        // Seul le jour de la semaine compte ici ; la date peut tomber après aujourd'hui.
        let aujourdhui = AdaptivePlanEngine.weekdayIndex(for: .now)
        p.programStartDate = Calendar.current.date(byAdding: .day, value: dernier - aujourdhui, to: .now)
        XCTAssertEqual(p.programStartDate.map { AdaptivePlanEngine.weekdayIndex(for: $0) }, dernier)
        XCTAssertEqual(AdaptivePlanEngine.bilanDeLaSemaine(p).prevues, 1)
    }

    // MARK: - La semaine de reprise

    @MainActor
    func testLaRepriseEstPlafonneeEtSansFractionne() throws {
        let p = profil()
        let plusLongue = try XCTUnwrap(p.weekSessions.compactMap { $0.session?.durationMinutes }.max())
        AdaptivePlanEngine.poserLaReprise(p, maintenant: .now)
        let ease = try XCTUnwrap(p.trainingEase)
        XCTAssertTrue(ease.noSpeedWork)
        XCTAssertEqual(ease.maxMinutes, max(AdaptivePlanEngine.minutesMinimumDeReprise,
                                            Int(Double(plusLongue) * AdaptivePlanEngine.partDeReprise)))
        XCTAssertTrue(ease.isActive(on: .now))
        XCTAssertFalse(ease.isActive(on: Calendar.current.date(byAdding: .day, value: 8, to: .now)!))
    }

    @MainActor
    func testLaRepriseNEcrasePasUnAllegementDuCoach() {
        let p = profil()
        let coach = TrainingEase(maxMinutes: 20, noSpeedWork: true,
                                 until: Calendar.current.date(byAdding: .day, value: 3, to: .now)!, reason: "Tendinite")
        p.trainingEase = coach
        AdaptivePlanEngine.poserLaReprise(p, maintenant: .now)
        XCTAssertEqual(p.trainingEase, coach)
    }

    /// Le chemin complet, tel qu'un lancement le déclenche : deux semaines sans ouvrir l'app.
    @MainActor
    func testUnRetourApresDeuxSemainesRepartEnDouceur() throws {
        let p = profil()
        p.programStartDate = Calendar.current.date(byAdding: .weekOfYear, value: -3, to: .now)
        AdaptivePlanEngine.refreshProgramForCurrentDate(p)
        XCTAssertEqual(p.weekNumber, 4)
        XCTAssertEqual(p.weekTier, 2)
        let plafond = try XCTUnwrap(p.trainingEase?.maxMinutes)
        let seances = p.weekSessions.compactMap(\.session).filter { $0.durationMinutes > 0 }
        XCTAssertFalse(seances.isEmpty)
        for s in seances {
            XCTAssertLessThanOrEqual(s.durationMinutes, plafond)
            XCTAssertNil(s.intervals, "une semaine de reprise n'a pas de fractionné")
        }
    }

    // MARK: - La séance d'hier

    @MainActor
    func testUneSeanceDHierPasFaiteSeDit() throws {
        let p = profil()
        let jour = try XCTUnwrap(joursCourus(p).first { $0 < 6 })
        XCTAssertTrue(AdaptivePlanEngine.seanceManqueeHier(p, aujourdhui: jour + 1))
        p.weekStrip = [DayStatus(weekday: jour, letter: "", state: .done)]
        XCTAssertFalse(AdaptivePlanEngine.seanceManqueeHier(p, aujourdhui: jour + 1))
    }

    @MainActor
    func testLeLundiNAPasDeVeilleDansLaSemaine() {
        XCTAssertFalse(AdaptivePlanEngine.seanceManqueeHier(profil(), aujourdhui: 0))
    }

    // MARK: - La série

    private func joursAvant(_ jours: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -jours, to: .now)!
    }

    func testUneSerieTientTroisJoursSansCourse() {
        XCTAssertFalse(Streak.estFinie(.init(count: 5, lastDay: joursAvant(Streak.toleratedGapDays))))
        XCTAssertTrue(Streak.estFinie(.init(count: 5, lastDay: joursAvant(Streak.toleratedGapDays + 1))))
    }

    func testUneSerieSansDateNEstPasJugee() {
        XCTAssertFalse(Streak.estFinie(.init(count: 23, lastDay: nil)))
        XCTAssertFalse(Streak.estFinie(.init(count: 0, lastDay: joursAvant(30))))
    }

    @MainActor
    func testUneSerieFinieRetombeAZeroAuLancement() {
        let p = profil()
        p.streak = 12
        p.lastStreakDate = joursAvant(10)
        AdaptivePlanEngine.refreshProgramForCurrentDate(p)
        XCTAssertEqual(p.streak, 0)
        XCTAssertNil(p.lastStreakDate)
    }
}
