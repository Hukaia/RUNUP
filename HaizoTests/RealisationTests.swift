import XCTest
@testable import Haizo

/// LA NOTE DE RÉALISATION (27 décembre 2026). La règle est en tête de `Realisation` : la part du
/// temps passée dans la fourchette, ce qui était prévu et pas couru comptant contre.
final class RealisationTests: XCTestCase {

    private let footing = WorkoutSession(title: "Footing", subtitle: "", durationMinutes: 60,
                                         pace: "6:00", zone: "Z2", kind: .easyFooting)
    /// 5 × 400 m à 4:00/km : 96 s par répétition.
    private let fractionne = WorkoutSession(title: "Fractionné 5 × 400 m", subtitle: "", durationMinutes: 45,
                                            pace: "4:00", zone: "Z5", kind: .vo2maxIntervals,
                                            intervals: IntervalStructure(reps: 5, repMeters: 400))

    private func continu(dans: Double, vite: Double = 0, lent: Double = 0, sansMesure: Double = 0) -> Realisation.Compteur {
        var c = Realisation.Compteur()
        c.compter(.onTarget, secondes: dans)
        c.compter(.tooFast, secondes: vite)
        c.compter(.tooSlow, secondes: lent)
        c.compter(.unknown, secondes: sansMesure)
        return c
    }

    // MARK: - Une séance continue

    /// L'exemple publié par Garmin : une heure prévue, cinquante minutes dans la fourchette.
    func testCinquanteMinutesSurSoixanteFont83() throws {
        let r = try XCTUnwrap(Realisation.bilan(continu(dans: 3000, lent: 600), seance: footing, discipline: .run))
        XCTAssertEqual(r.note, 83)
        XCTAssertEqual(r.niveau, .bienTenue)
        XCTAssertEqual(r.secondesNonCourues, 0)
    }

    /// Trente minutes parfaites, puis l'arrêt : la moitié prévue manque.
    func testUneSeanceArreteeAMiCheminFait50() throws {
        let r = try XCTUnwrap(Realisation.bilan(continu(dans: 1800), seance: footing, discipline: .run))
        XCTAssertEqual(r.secondesNonCourues, 1800)
        XCTAssertEqual(r.note, 50)
        XCTAssertEqual(r.niveau, .enPartie)
    }

    /// Courir plus longtemps que prévu ne retire rien.
    func testCourirPlusLongtempsNeCompteNiPourNiContre() throws {
        let r = try XCTUnwrap(Realisation.bilan(continu(dans: 3600, vite: 600), seance: footing, discipline: .run))
        XCTAssertEqual(r.secondesNonCourues, 0)
        XCTAssertEqual(r.note, 86)
    }

    /// Le signal perdu ou un arrêt au feu ont été courus : ils ne sont pas « pas couru ».
    func testLesSecondesSansAllureNeSontNiPourNiContre() throws {
        let r = try XCTUnwrap(Realisation.bilan(continu(dans: 3000, sansMesure: 600), seance: footing, discipline: .run))
        XCTAssertEqual(r.secondesNonCourues, 0)
        XCTAssertEqual(r.note, 100)
    }

    // MARK: - Une séance fractionnée

    /// Une répétition se juge sur son allure moyenne : 400 m en 95 s, c'est 3:57/km, dans la fourchette.
    func testUneRepetitionSeJugeSurSonAllureMoyenne() {
        var c = Realisation.Compteur()
        c.compterUneRepetition(secondes: 95, km: 0.4, cibleSecParKm: 240)
        c.compterUneRepetition(secondes: 80, km: 0.4, cibleSecParKm: 240)   // 3:20/km : trop vite
        c.compterUneRepetition(secondes: 110, km: 0.4, cibleSecParKm: 240)  // 4:35/km : trop lent
        XCTAssertEqual(c.repetitionsCourues, 3)
        XCTAssertEqual(c.repetitionsDansLaCible, 1)
        XCTAssertEqual(c.dansLaCible, 95)
        XCTAssertEqual(c.tropVite, 80)
        XCTAssertEqual(c.tropLent, 110)
    }

    /// Quatre répétitions justes sur cinq, la cinquième pas courue : elle compte pour ses 96 s prévues.
    func testUneRepetitionNonCourueCompteContre() throws {
        var c = Realisation.Compteur()
        for _ in 0..<4 { c.compterUneRepetition(secondes: 95, km: 0.4, cibleSecParKm: 240) }
        let r = try XCTUnwrap(Realisation.bilan(c, seance: fractionne, discipline: .run))
        XCTAssertEqual(r.repetitionsDansLaCible, 4)
        XCTAssertEqual(r.repetitionsPrevues, 5)
        XCTAssertEqual(r.secondesNonCourues, 96)
        XCTAssertEqual(r.note, 80)
        XCTAssertTrue(r.parRepetitions)
    }

    // MARK: - Les bandes

    func testLesBandesSontCellesDeGarmin() {
        func niveau(_ note: Int) -> Realisation.Niveau {
            Realisation(secondesDansLaCible: note, secondesTropVite: 100 - note, secondesTropLent: 0,
                        secondesNonCourues: 0, cibleSecParKm: 360).niveau
        }
        XCTAssertEqual(niveau(100), .bienTenue)
        XCTAssertEqual(niveau(67), .bienTenue)
        XCTAssertEqual(niveau(66), .enPartie)
        XCTAssertEqual(niveau(34), .enPartie)
        XCTAssertEqual(niveau(33), .peuTenue)
        XCTAssertEqual(niveau(0), .peuTenue)
    }

    // MARK: - Quand il n'y a pas de note

    func testPasDeNoteSansAllureQuiVeuilleDireQuelqueChose() {
        let c = continu(dans: 3000)
        XCTAssertNil(Realisation.bilan(c, seance: footing, discipline: .bike))
        XCTAssertNil(Realisation.bilan(c, seance: footing, discipline: .trail))
        XCTAssertNil(Realisation.bilan(c, seance: AdaptivePlanEngine.restSession, discipline: .run))
        var sansAllure = footing
        sansAllure.pace = "—"
        XCTAssertNil(Realisation.bilan(c, seance: sansAllure, discipline: .run))
        // Le témoin : la même course, à pied, sur la vraie séance, a sa note.
        XCTAssertNotNil(Realisation.bilan(c, seance: footing, discipline: .run))
    }

    /// Un départ annulé n'est pas une séance ratée.
    func testMoinsDUneMinuteJugeeNeFaitPasDeNote() {
        XCTAssertNil(Realisation.bilan(continu(dans: 30, sansMesure: 600), seance: footing, discipline: .run))
        XCTAssertNotNil(Realisation.bilan(continu(dans: 60), seance: footing, discipline: .run))
    }

    // MARK: - Ce qui est écrit

    func testLeDetailDitLaFourchetteEtCeQuiManque() throws {
        let r = try XCTUnwrap(Realisation.bilan(continu(dans: 1800, vite: 45), seance: footing, discipline: .run))
        XCTAssertEqual(r.fourchette.rapide, 340)
        XCTAssertEqual(r.fourchette.lente, 380)
        XCTAssertEqual(r.lignesDuDetail.count, 3)  // dans la fourchette, trop vite, pas couru
        XCTAssertEqual(Realisation.duree(45), "45 s")
        XCTAssertEqual(Realisation.duree(1800), "30 min")
    }

    // MARK: - L'enregistrement

    /// Une note enregistrée sans certaines clés se relit, sans arrêter le processus.
    func testUneNoteSansSesClesSeRelit() throws {
        let r = try JSONDecoder().decode(Realisation.self, from: Data("{}".utf8))
        XCTAssertEqual(r.note, 0)
        XCTAssertNil(r.repetitionsPrevues)
        let complete = Realisation(secondesDansLaCible: 3000, secondesTropVite: 0, secondesTropLent: 600,
                                   secondesNonCourues: 0, cibleSecParKm: 360)
        let relue = try JSONDecoder().decode(Realisation.self, from: JSONEncoder().encode(complete))
        XCTAssertEqual(relue, complete)
    }

    /// La montre arrive d'abord, le téléphone ensuite : la note du téléphone n'est pas perdue.
    func testLaNoteSuitQuandDeuxReleveDeLaMemeSortieSeCompletent() {
        let montre = RunRecord(title: "Footing", distanceKm: 10, durationSeconds: 3600, avgPace: "6:00",
                               avgHeartRate: 150, kcal: 600)
        let telephone = RunRecord(title: "Footing", distanceKm: 10, durationSeconds: 3600, avgPace: "6:00",
                                  avgHeartRate: 0, kcal: 0)
        telephone.realisation = Realisation(secondesDansLaCible: 3000, secondesTropVite: 0, secondesTropLent: 600,
                                            secondesNonCourues: 0, cibleSecParKm: 360)
        montre.completer(avec: telephone)
        XCTAssertEqual(montre.realisation?.note, 83)
    }
}
