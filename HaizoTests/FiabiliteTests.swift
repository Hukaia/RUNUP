import XCTest
import HealthKit
@testable import Haizo

/// LES CORRECTIONS DE FIABILITÉ (chantier 8 du check-up) dont la règle se vérifie sans appareil :
/// le widget après minuit, la même sortie enregistrée deux fois, l'ancre de l'import Santé.
final class FiabiliteTests: XCTestCase {

    /// Le 5 décembre 2026 est un samedi, le 6 un dimanche, le 7 un lundi.
    private func date(_ jour: Int, _ heure: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: jour, hour: heure))!
    }

    private func instantane(publieLe jour: Date, demainConnu: Bool = true, demainRepos: Bool = false,
                            demainCle: Bool = true) -> DailyGoalsSnapshot {
        var s = DailyGoalsSnapshot(progress: [1, 0.5, 0.8], streak: 4, accentThemeID: "rose", isLightMode: true,
                                   dailyGoalsDone: 1, dailyGoalsTotal: 3, activeCaloriesRemaining: 120,
                                   stepsRemaining: 900,
                                   weekStrip: [WidgetWeekDay(letter: "L", isDone: true, isToday: false)],
                                   activeCaloriesGoal: 500, stepsGoal: 8_000,
                                   heroNombre: "45′", heroTitre: "Footing", heroMesures: "45 min", heroFaite: true)
        s.jour = Calendar.current.startOfDay(for: jour)
        s.demainConnu = demainConnu
        s.demainRepos = demainRepos
        s.demainCle = demainCle
        s.demainNombre = demainRepos ? "Off" : "6 ×"
        s.demainTitre = demainRepos ? "Repos" : "Fractionné"
        return s
    }

    // MARK: - Le widget après minuit

    func testLeJourPublieResteTelQuel() {
        let s = instantane(publieLe: date(5, 9))
        XCTAssertEqual(s.pour(date(5, 23)), s)
    }

    func testApresMinuitLeWidgetMontreLaSeanceDuLendemain() {
        let lendemain = instantane(publieLe: date(5, 9)).pour(date(6, 7))
        XCTAssertEqual(lendemain.heroTitre, "Fractionné")
        XCTAssertEqual(lendemain.heroNombre, "6 ×")
        XCTAssertFalse(lendemain.heroFaite, "la séance de demain n'est pas encore faite")
        XCTAssertEqual(lendemain.progress, [0, 0, 0])
        XCTAssertEqual(lendemain.dailyGoalsDone, 0)
        XCTAssertEqual(lendemain.stepsRemaining, 8_000)
    }

    /// LA QUESTION DU MATIN SE POSE SUR LE WIDGET LE LENDEMAIN, avant que l'app ne republie :
    /// personne n'a encore répondu pour ce jour. Pas un jour de repos, pas le jour même si l'app
    /// a dit qu'on avait répondu.
    func testLeLendemainLaQuestionDuMatinSePose() {
        var publie = instantane(publieLe: date(5, 9))
        publie.questionDuMatin = false
        XCTAssertFalse(publie.pour(date(5, 23)).questionDuMatin, "le jour même : ce que l'app a publié")
        XCTAssertTrue(publie.pour(date(6, 7)).questionDuMatin)
        XCTAssertFalse(instantane(publieLe: date(5), demainRepos: true).pour(date(6, 7)).questionDuMatin)
        XCTAssertFalse(instantane(publieLe: date(6), demainConnu: false).pour(date(7, 7)).questionDuMatin)
        XCTAssertFalse(instantane(publieLe: date(5), demainCle: false).pour(date(6, 7)).questionDuMatin,
                       "un footing tranquille demain : la question ne se pose pas")
    }

    func testUnLendemainDeReposSAfficheEnRepos() {
        let lendemain = instantane(publieLe: date(5), demainRepos: true).pour(date(6, 7))
        XCTAssertTrue(lendemain.isRestDay)
        XCTAssertEqual(lendemain.dailyGoalsTotal, 2)
    }

    /// Le dimanche, la semaine suivante n'existe pas encore : rien plutôt que la séance d'hier.
    func testUnLendemainInconnuNeMontreAucuneSeance() {
        let lundi = instantane(publieLe: date(6), demainConnu: false).pour(date(7, 7))
        XCTAssertNil(lundi.heroTitre)
        XCTAssertNil(lundi.heroNombre)
        XCTAssertEqual(lundi.weekStrip.map(\.isDone), [false], "une nouvelle semaine commence")
    }

    func testDeuxJoursPlusTardPlusRienNEstAffiche() {
        let s = instantane(publieLe: date(4)).pour(date(6, 7))
        XCTAssertNil(s.heroTitre)
        XCTAssertEqual(s.progress, [0, 0, 0])
    }

    func testUnInstantaneDAvantLeJourSAfficheCommeAvant() {
        var s = instantane(publieLe: date(4))
        s.jour = nil
        XCTAssertEqual(s.pour(date(6)), s)
    }

    func testLEcartDeJourCompteEnJoursDuCalendrier() {
        XCTAssertEqual(JourPublie.ecart(publieLe: date(5, 23), maintenant: date(6, 0)), 1)
        XCTAssertEqual(JourPublie.ecart(publieLe: date(5, 0), maintenant: date(5, 23)), 0)
        XCTAssertNil(JourPublie.ecart(publieLe: date(5), maintenant: date(7)))
        XCTAssertNil(JourPublie.ecart(publieLe: date(6), maintenant: date(5)), "une horloge revenue en arrière")
    }

    // MARK: - La même sortie, enregistrée deux fois

    private func sortie(le jour: Date, discipline: Discipline = .run, coeur: Int = 0) -> RunRecord {
        RunRecord(date: jour, title: "Séance", distanceKm: 8, durationSeconds: 2_400,
                  avgPace: PaceModel.paceText(300), avgHeartRate: coeur, kcal: 0, elevationGainM: 0,
                  discipline: discipline)
    }

    func testLaMontreEtLeTelephoneLancesEnsembleSontLaMemeSortie() {
        let depart = date(5, 8)
        XCTAssertTrue(RunRecord.memeSortie((depart, .run), (depart.addingTimeInterval(40), .run)))
        XCTAssertTrue(RunRecord.memeSortie((depart, .trail), (depart.addingTimeInterval(40), .run)),
                      "la montre ne dit pas si c'était du trail")
        XCTAssertFalse(RunRecord.memeSortie((depart, .run), (depart.addingTimeInterval(40), .swim)),
                       "un enchaînement de triathlon n'est pas un doublon")
        XCTAssertFalse(RunRecord.memeSortie((depart, .run), (depart.addingTimeInterval(HealthRunImport.sameRunWindow), .run)))
    }

    func testLePremierReleveGardeSesDonneesEtPrendCeQuiLuiManque() {
        let telephone = sortie(le: date(5, 8))
        telephone.route = [RunRecord.RoutePoint(lat: 48.85, lng: 2.35)]
        let montre = sortie(le: date(5, 8), coeur: 151)
        montre.kcal = 610
        montre.route = []
        telephone.completer(avec: montre)
        XCTAssertEqual(telephone.avgHeartRate, 151)
        XCTAssertEqual(telephone.kcal, 610)
        XCTAssertEqual(telephone.route.count, 1, "le tracé du téléphone reste")
        montre.completer(avec: telephone)
        XCTAssertEqual(montre.route.count, 1, "la montre prend le tracé qu'elle n'a pas")
        XCTAssertEqual(montre.avgHeartRate, 151, "et garde son propre cœur")
    }

    // MARK: - L'ancre de l'import Santé

    func testSansAncreLaFenetreResteCelleDAvant() {
        let dernier = date(3)
        XCTAssertEqual(HealthRunImport.auPlusTot(aUneAncre: false, lastImport: dernier, now: date(5)),
                       HealthRunImport.window(lastImport: dernier, now: date(5)))
    }

    /// Une sortie de lundi versée dans Santé le mercredi, après une ouverture le mardi : l'ancienne
    /// fenêtre la manquait. Avec l'ancre, seule son ancienneté compte.
    func testAvecUneAncreUneSortieVerseeEnRetardEstRegardee() {
        let mercredi = date(9, 20)
        let lundiMatin = date(7, 8)
        let mardiSoir = date(8, 20)
        XCTAssertGreaterThan(HealthRunImport.window(lastImport: mardiSoir, now: mercredi), lundiMatin,
                             "l'ancienne fenêtre commençait après la sortie")
        XCTAssertLessThan(HealthRunImport.auPlusTot(aUneAncre: true, lastImport: mardiSoir, now: mercredi), lundiMatin)
    }

    func testLAncreSurvitAUnRedemarrage() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "FiabiliteTests.ancre"))
        defaults.removePersistentDomain(forName: "FiabiliteTests.ancre")
        XCTAssertNil(HealthRunImport.ancreEnregistree(defaults))
        HealthRunImport.enregistrer(ancre: HKQueryAnchor(fromValue: 42), defaults)
        XCTAssertNotNil(HealthRunImport.ancreEnregistree(defaults))
        defaults.removePersistentDomain(forName: "FiabiliteTests.ancre")
    }
}
