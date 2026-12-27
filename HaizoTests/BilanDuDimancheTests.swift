import XCTest
@testable import Haizo

/// LE BILAN DU DIMANCHE QUI RESTE LE BILAN (chantier 7 du check-up).
///
/// La notification partait chaque dimanche, même après une semaine vide, et touchée le lundi elle
/// ouvrait la semaine qui commence : 0 km.
final class BilanDuDimancheTests: XCTestCase {

    /// Le 2 décembre 2026 est un mercredi ; le 6 un dimanche, le 7 un lundi.
    private func date(_ jour: Int, _ heure: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: jour, hour: heure))!
    }

    private func sortie(le jour: Date) -> RunRecord {
        RunRecord(date: jour, title: "Séance", distanceKm: 8, durationSeconds: 2_400,
                  avgPace: PaceModel.paceText(300), avgHeartRate: 0, kcal: 0, elevationGainM: 0,
                  discipline: .run)
    }

    // MARK: - Quand la notification part

    func testUneSemaineAvecUneSeanceAnnonceSonBilanLeDimancheSoir() throws {
        let quand = try XCTUnwrap(BilanDuDimanche.quand(seancesDeLaSemaine: 1, maintenant: date(2)))
        XCTAssertEqual(quand.year, 2026)
        XCTAssertEqual(quand.month, 12)
        XCTAssertEqual(quand.day, 6)
        XCTAssertEqual(quand.hour, BilanDuDimanche.heure)
        XCTAssertEqual(quand.minute, 0)
    }

    func testUneSemaineVideNAnnonceRien() {
        XCTAssertNil(BilanDuDimanche.quand(seancesDeLaSemaine: 0, maintenant: date(2)))
    }

    /// Passé dimanche 19 h, rien : la semaine suivante n'a encore rien couru.
    func testDimancheSoirPasseRienNEstReporteALaSemaineSuivante() {
        XCTAssertNil(BilanDuDimanche.quand(seancesDeLaSemaine: 3, maintenant: date(6, 20)))
        XCTAssertNotNil(BilanDuDimanche.quand(seancesDeLaSemaine: 3, maintenant: date(6, 18)))
    }

    // MARK: - La semaine que l'écran montre

    func testLeLundiLeBilanEstCeluiDeLaSemaineQuiVientDeFinir() {
        let jeudi = date(3)
        let choix = BilanDuDimanche.semaineAMontrer(historique: [sortie(le: jeudi)], maintenant: date(7, 9))
        XCTAssertTrue(choix.passee)
        XCTAssertTrue(choix.semaine.contains(jeudi))
        XCTAssertEqual(BilanDeLaSemaine(historique: [sortie(le: jeudi)], semaine: choix.semaine).nombreDeSeances, 1)
    }

    func testLeLundiApresUneSortieLaSemaineQuiCommenceReprendLaMain() {
        let choix = BilanDuDimanche.semaineAMontrer(historique: [sortie(le: date(3)), sortie(le: date(7, 7))],
                                                     maintenant: date(7, 9))
        XCTAssertFalse(choix.passee)
        XCTAssertTrue(choix.semaine.contains(date(7, 7)))
    }

    func testLeMardiCEstLaSemaineEnCours() {
        let choix = BilanDuDimanche.semaineAMontrer(historique: [sortie(le: date(3))], maintenant: date(8))
        XCTAssertFalse(choix.passee)
    }

    func testUnLundiApresUneSemaineVideMontreLaSemaineEnCours() {
        let choix = BilanDuDimanche.semaineAMontrer(historique: [], maintenant: date(7, 9))
        XCTAssertFalse(choix.passee)
        XCTAssertTrue(choix.semaine.contains(date(7, 9)))
    }

    /// Regardée le lundi, la semaine passée ne se compare pas aux sorties qui la suivent.
    func testUnRecordSeCompareAuPasseSeulement() {
        let semaine = AdaptivePlanEngine.currentWeekRange(from: date(3))
        let historique = [sortie(le: date(3)), sortie(le: date(8))]
        XCTAssertEqual(BilanDeLaSemaine(historique: historique, semaine: semaine).record, .distance(km: 8))
    }

    // MARK: - Le genre d'une notification touchée

    func testLeGenreDUneNotificationToucheeEstUneListeFermee() {
        XCTAssertEqual(NotificationService.genre(identifiant: "haizo.weekly-recap-reminder", distante: false), "weekly_recap")
        XCTAssertEqual(NotificationService.genre(identifiant: "haizo.inactivity-reminder", distante: false), "inactivity")
        XCTAssertEqual(NotificationService.genre(identifiant: RappelsDeSeance.prefixe + ".3", distante: false), "session_reminder")
        XCTAssertEqual(NotificationService.genre(identifiant: UUID().uuidString, distante: false), "other")
        XCTAssertEqual(NotificationService.genre(identifiant: "haizo.weekly-recap-reminder", distante: true), "push")
    }

    // MARK: - Le bilan en double, laissé par l'ancien nom

    /// L'identifiant exact que l'ancien nom posait, répété chaque dimanche, est retiré ; ceux de
    /// Haizo restent. Le témoin compte autant que la cible : un filtre trop large effacerait le
    /// bilan de cette semaine, les rappels de séance ou les alertes météo.
    func testLeBilanRepeteDeLAncienNomEstRetireEtRienDeHaizo() {
        let ancien = NotificationService.prefixeDeLAncienNom
        let enAttente = [
            ancien + "weekly-recap-reminder",
            ancien + "daily-session-reminder",
            "haizo.weekly-recap-reminder",
            "haizo.inactivity-reminder",
            RappelsDeSeance.prefixe + ".3",
            UUID().uuidString,
        ]
        XCTAssertEqual(NotificationService.rappelsDeLAncienNom(parmi: enAttente),
                       [ancien + "weekly-recap-reminder", ancien + "daily-session-reminder"])
    }

    func testSansRappelDeLAncienNomRienNEstRetire() {
        XCTAssertEqual(NotificationService.rappelsDeLAncienNom(parmi: ["haizo.weekly-recap-reminder"]), [])
        XCTAssertEqual(NotificationService.rappelsDeLAncienNom(parmi: []), [])
    }
}
