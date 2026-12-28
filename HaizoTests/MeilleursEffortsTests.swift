import XCTest
@testable import Haizo

/// LES MEILLEURS EFFORTS ET LES TEMPS POSSIBLES (28 décembre 2026). La règle est en tête de
/// `MeilleursEfforts` : trois sources, de la plus fidèle à la plus approchée, et rien de plus
/// rapide que 2:34/km.
final class MeilleursEffortsTests: XCTestCase {

    private let origine = Date(timeIntervalSince1970: 1_780_000_000)
    private let jour: TimeInterval = 86_400

    /// Un tracé en ligne droite le long d'un méridien, un point tous les `pas` mètres, chaque
    /// tronçon couru à l'allure que `allure(metres)` donne pour sa position.
    private func trace(metres total: Double, pas: Double = 10,
                       allure: (Double) -> Double) -> [RunRecord.RoutePoint] {
        let degresParMetre = 180 / (.pi * 6_371_000.0)
        var points = [RunRecord.RoutePoint(lat: 45, lng: 5, time: origine)]
        var t: TimeInterval = 0
        // Des pas comptés en entiers : une distance accumulée en flottants tomberait à
        // 2 369,999… et décalerait d'un tronçon le bloc rapide.
        for i in 0..<Int((total / pas).rounded()) {
            let d = Double(i) * pas
            t += allure(d) * pas / 1_000
            points.append(RunRecord.RoutePoint(lat: 45 + (d + pas) * degresParMetre, lng: 5,
                                               time: origine.addingTimeInterval(t)))
        }
        return points
    }

    private func efforts(_ parDistance: [DistanceDEffort: Double]) -> EffortsDeLaSortie {
        EffortsDeLaSortie(parDistance)
    }

    // MARK: - Le tracé

    /// Un 10 km à 6:00/km avec cinq kilomètres à 4:00/km partis à 2,37 km : le meilleur 5 km est
    /// ce bloc, que les temps au kilomètre ne verraient pas (il ne commence pas sur une borne).
    func testLeTraceTrouveUnCinqKmPartiEntreDeuxBornes() throws {
        let route = trace(metres: 10_000) { d in (2_370..<7_370).contains(d) ? 240 : 360 }
        let r = MeilleursEfforts.dansLeTrace(route, distanceKm: 10)
        XCTAssertEqual(try XCTUnwrap(r[.cinqKm]), 1_200, accuracy: 1)
        XCTAssertEqual(try XCTUnwrap(r[.unKm]), 240, accuracy: 1)
        XCTAssertEqual(try XCTUnwrap(r[.dixKm]), 3_000, accuracy: 1)
        XCTAssertNil(r[.semi])
    }

    /// Le départ est interpolé entre deux points : un tracé à un point tous les 100 m trouve le
    /// même temps qu'un tracé dense.
    func testLeDepartEstInterpoleEntreDeuxPoints() throws {
        let route = trace(metres: 3_000, pas: 100) { _ in 300 }
        let r = MeilleursEfforts.dansLeTrace(route, distanceKm: 3)
        XCTAssertEqual(try XCTUnwrap(r[.unKm]), 300, accuracy: 0.5)
    }

    /// Sans heures sur les points (tracés d'avant le 20 décembre), le tracé ne dit rien.
    func testUnTraceSansHeuresNeDitRien() {
        let route = trace(metres: 6_000) { _ in 300 }.map { RunRecord.RoutePoint(lat: $0.lat, lng: $0.lng) }
        XCTAssertTrue(MeilleursEfforts.dansLeTrace(route, distanceKm: 6).isEmpty)
    }

    /// Un tracé qui ne s'accorde pas avec la distance enregistrée (à 20 % près) est trop bruité.
    func testUnTraceDesaccordeAvecLaDistanceEstEcarte() {
        let route = trace(metres: 6_000) { _ in 300 }
        XCTAssertTrue(MeilleursEfforts.dansLeTrace(route, distanceKm: 9).isEmpty)
        XCTAssertFalse(MeilleursEfforts.dansLeTrace(route, distanceKm: 6.5).isEmpty)
    }

    /// Un kilomètre « couru » en 1:50 n'est pas un effort, même découpé en tronçons sages.
    func testUnEffortTropRapidePourEtreVraiEstEcarte() {
        // Le kilomètre aberrant est écarté, pas la distance : le meilleur kilomètre plausible reste.
        let r = MeilleursEfforts.dansLesTempsAuKm([110, 360, 350])
        XCTAssertEqual(r[.unKm], 350)
        XCTAssertNil(MeilleursEfforts.dansLesTempsAuKm([110])[.unKm])
        let route = trace(metres: 3_000) { _ in 110 }
        XCTAssertNil(MeilleursEfforts.dansLeTrace(route, distanceKm: 3)[.unKm])
    }

    /// Un saut de GPS (300 m en une seconde, sous un pont) rend le tracé entier suspect : on se
    /// rabat sur les autres sources plutôt que d'y chercher des secondes.
    func testUnSautDeGPSRendLeTraceSuspect() {
        var route = trace(metres: 3_000) { _ in 300 }
        let degresParMetre = 180 / (.pi * 6_371_000.0)
        let milieu = route.count / 2
        for i in milieu..<route.count {
            route[i].lat += 300 * degresParMetre
            route[i].time = route[i].time?.addingTimeInterval(1)
        }
        XCTAssertTrue(MeilleursEfforts.dansLeTrace(route, distanceKm: 3.3).isEmpty)
    }

    // MARK: - Les temps au kilomètre

    func testLesTempsAuKmTrouventLaMeilleureFenetreDeKilometresEntiers() {
        let r = MeilleursEfforts.dansLesTempsAuKm([300, 290, 280, 270, 260, 250, 400])
        XCTAssertEqual(r[.unKm], 250)
        XCTAssertEqual(r[.cinqKm], 1_350)
        XCTAssertNil(r[.dixKm])
        XCTAssertNil(r[.semi], "Le semi ne se mesure pas en kilomètres entiers")
    }

    func testUnTempsIllisibleEcarteLaSourceEntiere() {
        let r = MeilleursEfforts.calculer(route: [], splits: ["5:00", "—", "4:50", "4:40", "4:30", "4:20"],
                                          distanceKm: 6.4, durationSeconds: 1_900)
        XCTAssertNil(r[.cinqKm], "Une fenêtre qui saute un kilomètre mesurerait 4 km")
    }

    // MARK: - La sortie entière

    func testUneSortieJusteAuDessusDUneDistanceCompteRameneeACelleCi() throws {
        let dix = MeilleursEfforts.surLaSortieEntiere(distanceKm: 10.3, durationSeconds: 3_000)
        XCTAssertEqual(try XCTUnwrap(dix[.dixKm]), 3_000 * 10 / 10.3, accuracy: 0.01)
        XCTAssertNil(dix[.cinqKm], "10,3 km est bien plus qu'un 5 km : sans tracé, on ne sait pas où il était")
        let semi = MeilleursEfforts.surLaSortieEntiere(distanceKm: 21.2, durationSeconds: 6_000)
        XCTAssertEqual(try XCTUnwrap(semi[.semi]), 6_000 * 21.0975 / 21.2, accuracy: 0.01)
        XCTAssertTrue(MeilleursEfforts.surLaSortieEntiere(distanceKm: 9.9, durationSeconds: 3_000)[.dixKm] == nil,
                      "Une sortie plus courte que la distance ne la contient pas")
    }

    /// Une source plus fidèle n'est jamais remplacée par une approximation plus flatteuse.
    func testLeTracePasseAvantLaSortieEntiere() throws {
        let route = trace(metres: 10_000) { d in d < 5_000 ? 300 : 330 }
        // Durée totale volontairement trop flatteuse : la sortie entière dirait 2 500 s.
        let r = MeilleursEfforts.calculer(route: route, splits: [], distanceKm: 10, durationSeconds: 2_500)
        XCTAssertEqual(try XCTUnwrap(r[.dixKm]), 3_150, accuracy: 1)
    }

    // MARK: - Records, années, exploits

    func testLesRecordsGardentLeMeilleurEtLePlusAncienAEgalite() throws {
        let sorties = [
            (date: origine, efforts: efforts([.cinqKm: 1_500])),
            (date: origine + jour, efforts: efforts([.cinqKm: 1_450, .unKm: 280])),
            (date: origine + 2 * jour, efforts: efforts([.cinqKm: 1_450])),
        ]
        let r = MeilleursEfforts.records(sorties)
        XCTAssertEqual(r[.cinqKm]?.secondes, 1_450)
        XCTAssertEqual(r[.cinqKm]?.date, origine + jour)
        XCTAssertEqual(r[.unKm]?.secondes, 280)
    }

    func testLesRecordsSeRangentParAnneeLaPlusRecenteDabord() throws {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let en2025 = try XCTUnwrap(calendrier.date(from: DateComponents(year: 2025, month: 6, day: 1)))
        let en2026 = try XCTUnwrap(calendrier.date(from: DateComponents(year: 2026, month: 6, day: 1)))
        let groupes = MeilleursEfforts.parAnnee([
            (date: en2025, efforts: efforts([.cinqKm: 1_400])),
            (date: en2026, efforts: efforts([.cinqKm: 1_480])),
        ], calendrier: calendrier)
        XCTAssertEqual(groupes.map { $0.annee }, [2026, 2025])
        XCTAssertEqual(groupes.first?.records[.cinqKm]?.secondes, 1_480)
    }

    func testUnRecordUnMeilleurDeLAnneeEtUnPremierEffort() throws {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let an2025 = try XCTUnwrap(calendrier.date(from: DateComponents(year: 2025, month: 6, day: 1)))
        let mars = try XCTUnwrap(calendrier.date(from: DateComponents(year: 2026, month: 3, day: 1)))
        let juin = try XCTUnwrap(calendrier.date(from: DateComponents(year: 2026, month: 6, day: 1)))
        let avant = [
            (date: an2025, efforts: efforts([.cinqKm: 1_400])),
            (date: mars, efforts: efforts([.cinqKm: 1_500])),
        ]
        let deLAnnee = MeilleursEfforts.exploits(de: (date: juin, efforts: efforts([.cinqKm: 1_450, .dixKm: 3_000])),
                                                 parmi: avant, calendrier: calendrier)
        XCTAssertEqual(deLAnnee[.cinqKm], .meilleurDeLAnnee)
        XCTAssertNil(deLAnnee[.dixKm], "Un premier 10 km n'a rien battu")
        let record = MeilleursEfforts.exploits(de: (date: juin, efforts: efforts([.cinqKm: 1_390])),
                                               parmi: avant, calendrier: calendrier)
        XCTAssertEqual(record[.cinqKm], .record)
    }

    /// Relue dans six mois, une sortie qui était un record le reste : les sorties d'après ne
    /// comptent pas.
    func testLesSortiesPosterieuresNeRetirentPasUnExploit() {
        let plusTard = [(date: origine + 30 * jour, efforts: efforts([.cinqKm: 1_300])),
                        (date: origine - 30 * jour, efforts: efforts([.cinqKm: 1_500]))]
        let r = MeilleursEfforts.exploits(de: (date: origine, efforts: efforts([.cinqKm: 1_400])), parmi: plusTard)
        XCTAssertEqual(r[.cinqKm], .record)
    }

    // MARK: - Les temps possibles

    func testLaFormeRetientLeMeilleurVdotEtIgnoreLeKilometre() throws {
        let sorties = [
            (date: origine - 10 * jour, efforts: efforts([.cinqKm: 1_500, .unKm: 200])),
            (date: origine - 5 * jour, efforts: efforts([.dixKm: 2_880])),
        ]
        let forme = try XCTUnwrap(PredictionDeTemps.forme(sorties, au: origine))
        let vdotCinq = try XCTUnwrap(Vdot.depuisPerformanceBrut(km: 5, secondes: 1_500))
        let vdotDix = try XCTUnwrap(Vdot.depuisPerformanceBrut(km: 10, secondes: 2_880))
        XCTAssertEqual(forme.vdot, max(vdotCinq, vdotDix), accuracy: 0.001)
        XCTAssertNotEqual(forme.source, .unKm)
    }

    func testLaFormeOublieCeQuiADouzeSemainesEtPlus() {
        let sorties = [(date: origine - 85 * jour, efforts: efforts([.cinqKm: 1_200]))]
        XCTAssertNil(PredictionDeTemps.forme(sorties, au: origine))
    }

    func testLEvolutionEstNegativeQuandOnVaPlusVite() throws {
        let sorties = [
            (date: origine - 40 * jour, efforts: efforts([.dixKm: 3_000])),
            (date: origine - 3 * jour, efforts: efforts([.dixKm: 2_900])),
        ]
        let ecart = try XCTUnwrap(PredictionDeTemps.evolution(sorties, km: 10, au: origine))
        XCTAssertLessThan(ecart, 0)
        XCTAssertNil(PredictionDeTemps.evolution(Array(sorties.prefix(1)), km: 10, au: origine),
                     "La même forme aux deux dates n'est pas une nouvelle")
    }

    // MARK: - L'enregistrement

    func testDesEffortsSansCleSeDecodentEnVersionZero() throws {
        let e = try JSONDecoder().decode(EffortsDeLaSortie.self, from: Data("{}".utf8))
        XCTAssertEqual(e.version, 0)
        XCTAssertTrue(e.estVide)
    }

    func testSeuleLaCourseSurRouteADesEfforts() {
        let velo = RunRecord(title: "Vélo", distanceKm: 10.2, durationSeconds: 1_500, avgPace: "2:27",
                             avgHeartRate: 0, kcal: 0, discipline: .bike)
        XCTAssertNil(velo.effortsAJour())
        XCTAssertNil(velo.efforts)
        let course = RunRecord(title: "Course", distanceKm: 10.2, durationSeconds: 3_060, avgPace: "5:00",
                               avgHeartRate: 0, kcal: 0, discipline: .run)
        let e = course.effortsAJour()
        XCTAssertEqual(e?.version, EffortsDeLaSortie.versionCourante)
        XCTAssertNotNil(course.effortsConnus?[.dixKm])
    }

    // MARK: - La fréquence cardiaque moyenne

    /// Elle était enregistrée comme le DERNIER chiffre reçu.
    func testLaMoyenneCardiaqueSeFaitSurLeTempsCouruEtIgnoreLesTrous() {
        var m = MoyenneCardiaque()
        XCTAssertEqual(m.moyenne, 0)
        for _ in 0..<50 { m.compter(145) }
        m.compter(nil)
        m.compter(0)
        for _ in 0..<10 { m.compter(178) }
        XCTAssertEqual(m.secondes, 60)
        let attendue: Double = (145.0 * 50.0 + 178.0 * 10.0) / 60.0
        XCTAssertEqual(m.moyenne, Int(attendue.rounded()))
        XCTAssertNotEqual(m.moyenne, 178)
    }

    func testUnEcartDeTempsSEcritEnSecondesPuisEnMinutes() {
        XCTAssertEqual(TimeFormat.ecart(12.4), "12 s")
        XCTAssertEqual(TimeFormat.ecart(65), "1 min 05")
        XCTAssertEqual(TimeFormat.ecart(-3), "0 s")
    }
}
