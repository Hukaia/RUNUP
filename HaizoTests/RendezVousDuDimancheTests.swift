import XCTest
import SwiftData
@testable import Haizo

/// Le rendez-vous du dimanche : quand il s'ouvre, ce qu'il annonce, et que ce qu'il annonce est
/// ce que le moteur générera lundi. Voir `RendezVousDuDimanche`.
final class RendezVousDuDimancheTests: XCTestCase {

    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        c.locale = Locale(identifier: "fr_FR")
        return c
    }()

    /// Dimanche 20 décembre 2026.
    private var dimanche: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 20))! }
    private func a(_ h: Int, minute: Int = 0, decalage: Int = 0) -> Date {
        let jour = cal.date(byAdding: .day, value: decalage, to: dimanche)!
        return cal.date(bySettingHour: h, minute: minute, second: 0, of: jour)!
    }

    // MARK: - Quand

    func testIlSOuvreLeDimancheA18h() {
        XCTAssertFalse(RendezVousDuDimanche.estOuvert(maintenant: a(17, minute: 59), calendrier: cal))
        XCTAssertTrue(RendezVousDuDimanche.estOuvert(maintenant: a(18), calendrier: cal))
        XCTAssertTrue(RendezVousDuDimanche.estOuvert(maintenant: a(23), calendrier: cal))
        XCTAssertFalse(RendezVousDuDimanche.estOuvert(maintenant: a(19, decalage: -1), calendrier: cal), "pas le samedi")
        XCTAssertFalse(RendezVousDuDimanche.estOuvert(maintenant: a(8, decalage: 1), calendrier: cal), "le lundi, c'est fini")
    }

    func testLaNotificationVisLeDimancheDeLaSemaine() {
        XCTAssertEqual(RendezVousDuDimanche.prochain(maintenant: a(9, decalage: -3), calendrier: cal), a(18))
        XCTAssertNil(RendezVousDuDimanche.prochain(maintenant: a(18, minute: 30), calendrier: cal), "passé")
    }

    func testIlNeSOuvreSeulQuUneFoisParDimanche() {
        XCTAssertTrue(RendezVousDuDimanche.doitSOuvrirSeul(vuLe: nil, maintenant: a(19), calendrier: cal))
        XCTAssertFalse(RendezVousDuDimanche.doitSOuvrirSeul(vuLe: a(18, minute: 30), maintenant: a(21), calendrier: cal))
        XCTAssertTrue(RendezVousDuDimanche.doitSOuvrirSeul(vuLe: a(19, decalage: -7), maintenant: a(19), calendrier: cal),
                      "vu le dimanche d'avant")
        XCTAssertFalse(RendezVousDuDimanche.doitSOuvrirSeul(vuLe: nil, maintenant: a(12), calendrier: cal), "avant 18 h")
    }

    // MARK: - Ce qu'il dit

    private func seance(_ kind: SessionKind, minutes: Int, titre: String = "Séance") -> WorkoutSession {
        WorkoutSession(title: titre, subtitle: "", durationMinutes: minutes, pace: "5:30", zone: "Z2", kind: kind)
    }

    private func semaine(_ mouvement: RendezVousDuDimanche.Mouvement,
                         bloc: AdaptivePlanEngine.TrainingBlock = .base,
                         avant: AdaptivePlanEngine.TrainingBlock? = .base,
                         course: Int? = nil,
                         jours: [PlannedDay] = []) -> RendezVousDuDimanche.Semaine {
        RendezVousDuDimanche.Semaine(numero: 8, total: 12, bloc: bloc, blocPrecedent: avant, mouvement: mouvement,
                                     jours: jours, lundi: a(0, decalage: 1), prevues: 4, faites: 4,
                                     semainesAvantLaCourse: course)
    }

    func testLeMotDitCeQuiChangeEtPourquoi() {
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.monte), calendrier: cal).contains(String(localized: "Tu as tenu ta semaine, et tes ressentis étaient bons : je monte d'un cran.")))
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.descend), calendrier: cal).contains(String(localized: "Ta semaine a été dure : je baisse d'un cran pour que tu récupères.")))
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.retenu), calendrier: cal).contains(String(localized: "Moins de la moitié des séances faites cette semaine : je garde le même niveau, sans monter.")))
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.reprise), calendrier: cal).contains(String(localized: "On repart en douceur : séances plus courtes, et pas de fractionné.")))
        XCTAssertEqual(RendezVousDuDimanche.motDuCoach(semaine(.enCours), calendrier: cal), "",
                       "la semaine en cours n'a rien à comparer")
    }

    func testLeMotAnnonceLeChangementDeBloc() {
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.stable, bloc: .specifique, avant: .base), calendrier: cal)
            .contains(String(localized: "On entre dans le bloc spécifique : les séances se rapprochent de l'allure de ta course.")))
        XCTAssertFalse(RendezVousDuDimanche.motDuCoach(semaine(.stable, bloc: .specifique, avant: .specifique), calendrier: cal)
            .contains(String(localized: "On entre dans le bloc spécifique : les séances se rapprochent de l'allure de ta course.")),
                       "on ne l'annonce qu'en y entrant")
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.stable, bloc: .affutage, avant: .specifique), calendrier: cal)
            .contains(String(localized: "Début de l'affûtage : moins de volume, pour arriver frais le jour J.")))
    }

    func testLeMotCompteLesSemainesAvantLaCourse() {
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.stable, course: 4), calendrier: cal).contains(String(localized: "Plus que \(4) semaines avant ta course.")))
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.stable, course: 1), calendrier: cal).contains(String(localized: "Plus qu'une semaine avant ta course.")))
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.stable, course: 0), calendrier: cal).contains(String(localized: "C'est la semaine de ta course.")))
    }

    func testLaSeanceCleEstLeFractionneSinonLaSortieLongue() {
        let fractionne = PlannedDay(weekday: 3, session: seance(.vo2maxIntervals, minutes: 50, titre: "Fractionné"))
        let longue = PlannedDay(weekday: 6, session: seance(.longRun, minutes: 80, titre: "Sortie longue"))
        let footing = PlannedDay(weekday: 1, session: seance(.easyFooting, minutes: 40))
        XCTAssertEqual(RendezVousDuDimanche.seanceCle([footing, longue, fractionne])?.weekday, 3)
        XCTAssertEqual(RendezVousDuDimanche.seanceCle([footing, longue])?.weekday, 6)
        XCTAssertNil(RendezVousDuDimanche.seanceCle([footing]))
        XCTAssertTrue(RendezVousDuDimanche.motDuCoach(semaine(.stable, jours: [footing, fractionne]), calendrier: cal)
            .contains(RendezVousDuDimanche.nomDuJour(3, calendrier: cal)))
        XCTAssertEqual(RendezVousDuDimanche.nomDuJour(3, calendrier: cal), "jeudi", "0 = lundi")
    }

    // MARK: - Ce qu'il annonce est ce que lundi générera

    @MainActor
    func testLaSemaineAnnonceeEstCelleQueLeMoteurGenere() throws {
        let container = try ModelContainer(for: UserProfile.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let p = UserProfile(name: "Test")
        p.goalId = .race
        p.raceDistance = .semi
        p.level = .intermediaire
        p.runningDays = [0, 2, 4, 6]
        p.preferredLongRunDay = 6
        p.programStartDate = Date()
        p.raceDate = Calendar.current.date(byAdding: .weekOfYear, value: 12, to: Date())
        container.mainContext.insert(p)
        AdaptivePlanEngine.applyProgramSettingsChange(p)

        let annoncee = try XCTUnwrap(RendezVousDuDimanche.aVenir(p, maintenant: Date()))
        XCTAssertEqual(annoncee.numero, p.weekNumber + 1)
        let bilan = AdaptivePlanEngine.bilanDeLaSemaine(p)
        let transition = AdaptivePlanEngine.transitionDeSemaine(
            palier: p.weekTier, sommeRPE: p.weekRPESum, nombreRPE: p.weekRPECount,
            seancesPrevues: bilan.prevues, seancesFaites: bilan.faites, semainesEcoulees: 1,
            premiereSemaine: p.weekNumber == 1)
        let generee = AdaptivePlanEngine.generateWeekSessions(weekNumber: p.weekNumber + 1, tier: transition.palier, profile: p)
        XCTAssertEqual(annoncee.jours.map { $0.session?.durationMinutes ?? 0 }, generee.map { $0.session?.durationMinutes ?? 0 })
        XCTAssertGreaterThan(annoncee.seances, 0)
    }

    /// La graine des captures : sans elle, le coach de la fiche App Store disait « moins de la
    /// moitié des séances faites » (capture du 20 décembre 2026). Le témoin d'abord, la semaine
    /// non cochée, pour prouver que le test sait voir la différence.
    @MainActor
    func testLaSemaineDeDemonstrationEstTenueEtFaitMonter() throws {
        let container = try ModelContainer(for: UserProfile.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let p = UserProfile(name: "Test")
        p.goalId = .race
        p.raceDistance = .semi
        p.level = .intermediaire
        p.runningDays = [0, 2, 4, 6]
        p.preferredLongRunDay = 6
        p.programStartDate = PlanSemaineModele.lundi(de: Date(), calendrier: .current)
        p.raceDate = Calendar.current.date(byAdding: .weekOfYear, value: 12, to: Date())
        container.mainContext.insert(p)
        AdaptivePlanEngine.applyProgramSettingsChange(p)

        let avant = try XCTUnwrap(RendezVousDuDimanche.aVenir(p, maintenant: Date()))
        XCTAssertEqual(avant.mouvement, .retenu, "témoin : rien de coché, le coach retient")

        CaptureSeed.tenirLaSemaine(p)
        let bilan = AdaptivePlanEngine.bilanDeLaSemaine(p)
        XCTAssertGreaterThan(bilan.prevues, 0)
        XCTAssertEqual(bilan.faites, bilan.prevues)
        let apres = try XCTUnwrap(RendezVousDuDimanche.aVenir(p, maintenant: Date()))
        XCTAssertEqual(apres.mouvement, .monte)
    }

    @MainActor
    func testRienAAnnoncerHorsDUnProgrammeEnCours() throws {
        let container = try ModelContainer(for: UserProfile.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let p = UserProfile(name: "Test")
        p.programPhase = .freerun
        container.mainContext.insert(p)
        XCTAssertNil(RendezVousDuDimanche.aVenir(p, maintenant: Date()))
        XCTAssertNil(RendezVousDuDimanche.enCours(p, maintenant: Date()))
    }
}
