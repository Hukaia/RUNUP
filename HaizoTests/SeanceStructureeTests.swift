import XCTest
@testable import Haizo

/// La séance telle qu'une montre la suit (plan des montres, étape 2). Voir `SeanceStructuree`.
final class SeanceStructureeTests: XCTestCase {

    private func seance(_ minutes: Int, allure: String, zone: String, kind: SessionKind?,
                        intervalles: IntervalStructure? = nil) -> WorkoutSession {
        WorkoutSession(title: "Séance", subtitle: "", durationMinutes: minutes, pace: allure, zone: zone,
                       kind: kind, intervals: intervalles)
    }

    /// 6 × 800 m à 4:00 : échauffement, (effort, récup) × 5, un dernier effort, retour au calme.
    func testUnFractionne() throws {
        let s = try XCTUnwrap(SeanceStructuree.depuis(
            seance(52, allure: "4:00", zone: "Z4", kind: .vo2maxIntervals,
                   intervalles: IntervalStructure(reps: 6, repMeters: 800))))
        XCTAssertEqual(s.elements.count, 4)
        guard case .pas(let echauffement) = s.elements[0],
              case .repetition(let fois, let bloc) = s.elements[1],
              case .pas(let dernier) = s.elements[2],
              case .pas(let retour) = s.elements[3] else { return XCTFail("\(s.elements)") }
        XCTAssertEqual(echauffement.intensite, .echauffement)
        XCTAssertNil(echauffement.cible, "on s'échauffe à l'aise, sans cible")
        XCTAssertEqual(fois, 5)
        XCTAssertEqual(bloc.map(\.intensite), [.effort, .recuperation])
        XCTAssertEqual(bloc[0].duree, .distance(metres: 800))
        XCTAssertEqual(bloc[0].cible, SeanceStructuree.Fourchette(rapide: 235, lente: 245))
        XCTAssertEqual(bloc[1].duree, .temps(secondes: 90))
        XCTAssertEqual(dernier, bloc[0], "la dernière répétition n'a pas de récup derrière elle")
        XCTAssertEqual(retour.intensite, .retourAuCalme)
        // 52 min = 10 min + 6 × 3 min 12 + 5 × 1 min 30 + le reste.
        XCTAssertEqual(s.dureeEstimee(allure: 240), 52 * 60)
    }

    /// Une seule répétition : pas de bloc à répéter.
    func testUneSeuleRepetition() throws {
        let s = try XCTUnwrap(SeanceStructuree.depuis(
            seance(30, allure: "4:00", zone: "Z4", kind: .vo2maxIntervals,
                   intervalles: IntervalStructure(reps: 1, repMeters: 3000))))
        XCTAssertFalse(s.elements.contains { if case .repetition = $0 { return true } else { return false } })
    }

    func testUnTempo() throws {
        let s = try XCTUnwrap(SeanceStructuree.depuis(seance(50, allure: "4:30", zone: "Z3", kind: .tempoRun)))
        guard case .pas(let milieu) = s.elements[1] else { return XCTFail() }
        XCTAssertEqual(milieu.intensite, .effort)
        XCTAssertEqual(milieu.cible, SeanceStructuree.Fourchette(rapide: 265, lente: 275))
        XCTAssertEqual(s.dureeEstimee(allure: nil), 50 * 60)
    }

    func testUnFootingEstUnPasAvecUneMargeLarge() throws {
        let s = try XCTUnwrap(SeanceStructuree.depuis(seance(45, allure: "6:00", zone: "Z2", kind: .easyFooting)))
        XCTAssertEqual(s.elements, [.pas(.init(intensite: .continu, duree: .temps(secondes: 2700),
                                                cible: .init(rapide: 345, lente: 375)))])
    }

    /// Sans allure au plan, pas de cible inventée.
    func testSansAllurePasDeCible() throws {
        let s = try XCTUnwrap(SeanceStructuree.depuis(seance(45, allure: "—", zone: "Z2", kind: .easyFooting)))
        guard case .pas(let pas) = s.elements[0] else { return XCTFail() }
        XCTAssertNil(pas.cible)
    }

    /// Ce qui ne se court pas ne part pas sur la montre.
    func testCeQuiNeSeCourtPasNePartPas() {
        XCTAssertNil(SeanceStructuree.depuis(seance(0, allure: "", zone: "", kind: .rest)))
        XCTAssertNil(SeanceStructuree.depuis(seance(45, allure: "", zone: "Z2", kind: .triSwimEndurance)))
        XCTAssertNil(SeanceStructuree.depuis(seance(60, allure: "", zone: "Z2", kind: .triBikeEndurance)))
        XCTAssertNil(SeanceStructuree.depuis(seance(60, allure: "", zone: "Z3", kind: .triBrick)))
        XCTAssertNil(SeanceStructuree.depuis(seance(50, allure: "", zone: "", kind: .hyroxStationRameur)))
    }

    // MARK: - Le déroulé lisible (rendez-vous du dimanche)

    /// Le 6 × 800 m se lit dans l'ordre : échauffement, « 5 fois » suivi de ses deux pas décalés,
    /// le dernier effort, le retour au calme. La fourchette d'allure est dans le détail de l'effort.
    func testLeDerouleSeLitDansLOrdre() throws {
        let s = try XCTUnwrap(SeanceStructuree.depuis(
            seance(52, allure: "4:00", zone: "Z4", kind: .vo2maxIntervals,
                   intervalles: IntervalStructure(reps: 6, repMeters: 800))))
        let lignes = s.lignes(locale: Locale(identifier: "fr_FR"))
        // Six fois, comme le titre : le dernier effort, sans récupération après lui, est compté
        // dans la répétition au lieu d'être écrit à part (« 5 fois » puis un effort isolé).
        XCTAssertEqual(lignes.map(\.intensite), [.echauffement, nil, .effort, .recuperation, .retourAuCalme])
        XCTAssertEqual(lignes[1].libelle, String(localized: "\(6) fois"))
        XCTAssertEqual(lignes.map(\.dansLaRepetition), [false, false, true, true, false])
        XCTAssertEqual(lignes.map(\.id), Array(0..<5), "des identifiants uniques pour la liste")
        // La montre, elle, garde sa forme : cinq paires puis un dernier effort.
        XCTAssertEqual(s.elements.count, 4)
        XCTAssertTrue(lignes[2].detail.contains(PaceModel.formatDuration(235)), lignes[2].detail)
        XCTAssertTrue(lignes[2].detail.contains(PaceModel.formatDuration(245)), lignes[2].detail)
        XCTAssertFalse(lignes[0].detail.contains("·"), "l'échauffement n'a pas de cible : " + lignes[0].detail)
    }

    func testUneDistanceDePlusDUnKilometreSeLitEnKilometres() {
        let pas = SeanceStructuree.Pas(intensite: .effort, duree: .distance(metres: 3000), cible: nil)
        XCTAssertEqual(SeanceStructuree.detail(pas, locale: Locale(identifier: "fr_FR")), "3,0 km")
    }
}
