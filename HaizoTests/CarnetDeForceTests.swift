import XCTest
@testable import Haizo

/// LE CARNET DE FORCE (28 décembre 2026). La règle est en tête de `CarnetDeForce`.
final class CarnetDeForceTests: XCTestCase {

    private let lundi = Date(timeIntervalSince1970: 1_780_000_000)
    private let jour: TimeInterval = 86_400

    // MARK: - La prescription

    func testLaForceDesJambesArriveAvecSesSixGestesDansLOrdre() {
        let prevus = CarnetDeForce.prevus(pour: .hyroxForceJambes, phase: .base)
        XCTAssertEqual(prevus.map(\.exercice.id), ["squat", "souleve_roumain", "fentes", "developpe", "tirage", "gainage"])
        XCTAssertEqual(prevus.first?.series, 4)
        XCTAssertEqual(prevus.first?.quantite, 8)
    }

    /// Le carnet prévoit exactement ce que la fiche a montré : la même lecture de la phase.
    func testLaPhaseSpecifiqueChangeLaPrescription() {
        let specifique = CarnetDeForce.prevus(pour: .hyroxForceJambes, phase: .specifique)
        XCTAssertEqual(specifique.first?.quantite, 5)
    }

    func testLaMobiliteEtLaCourseNOntRienANoter() {
        XCTAssertTrue(CarnetDeForce.prevus(pour: .hyroxMobilite, phase: .base).isEmpty)
        XCTAssertTrue(CarnetDeForce.prevus(pour: .easyFooting, phase: .base).isEmpty)
        XCTAssertTrue(CarnetDeForce.prevus(pour: nil, phase: .base).isEmpty)
    }

    func testForceEtStationsNoteSesDeuxGestesDeForce() {
        XCTAssertEqual(CarnetDeForce.prevus(pour: .hyroxForceEtStations, phase: .base).map(\.exercice.id),
                       ["squat", "souleve_roumain"])
    }

    /// Chaque geste de chaque travail complémentaire a sa place dans le catalogue (ou nil pour la
    /// mobilité) : un geste ajouté au programme sans être relié ici décalerait tous les suivants.
    func testChaqueGesteDuProgrammeEstRelieAuCatalogue() {
        for travail in ProgrammeHyrox.TravailComplementaire.allCases {
            for phase in [PhaseHyrox.base, .specifique] {
                XCTAssertEqual(travail.gestes(phase: phase).count, CarnetDeForce.exercicesDuTravail(travail).count,
                               "\(travail)")
            }
        }
    }

    // MARK: - La charge du jour

    private func seance(_ date: Date, _ quantites: [Int], charge: Double?, exercice: String = "squat") -> (date: Date, series: [SerieFaite]) {
        (date: date, series: quantites.map { SerieFaite(exercice: exercice, quantite: $0, chargeKg: charge) })
    }

    func testToutReussiAjouteDeuxKilosEtDemi() {
        let p = CarnetDeForce.chargeProposee(CarnetDeForce.squat, objectif: 8,
                                             seances: [seance(lundi, [8, 8, 8], charge: 40)], avant: lundi + jour)
        XCTAssertEqual(p, 42.5)
    }

    func testUneSerieManqueeGardeLaCharge() {
        let p = CarnetDeForce.chargeProposee(CarnetDeForce.squat, objectif: 8,
                                             seances: [seance(lundi, [8, 8, 6], charge: 40)], avant: lundi + jour)
        XCTAssertEqual(p, 40)
    }

    func testCestLaDerniereSeanceQuiCompteEtPasUneUlterieure() {
        let seances = [seance(lundi - 7 * jour, [8, 8, 8], charge: 30),
                       seance(lundi, [8, 8, 8], charge: 40),
                       seance(lundi + 3 * jour, [8, 8, 8], charge: 60)]
        XCTAssertEqual(CarnetDeForce.chargeProposee(CarnetDeForce.squat, objectif: 8, seances: seances, avant: lundi + jour), 42.5)
    }

    func testSansPrecedentOuSansChargeRienNEstPropose() {
        XCTAssertNil(CarnetDeForce.chargeProposee(CarnetDeForce.squat, objectif: 8, seances: [], avant: lundi))
        XCTAssertNil(CarnetDeForce.chargeProposee(CarnetDeForce.gainage, objectif: 30,
                                                  seances: [seance(lundi, [30], charge: nil, exercice: "gainage")],
                                                  avant: lundi + jour))
        // Une séance d'un AUTRE exercice ne vaut pas précédent.
        XCTAssertNil(CarnetDeForce.chargeProposee(CarnetDeForce.squat, objectif: 8,
                                                  seances: [seance(lundi, [8], charge: 50, exercice: "tirage")],
                                                  avant: lundi + jour))
    }

    // MARK: - La carte

    func testLesSeriesSeComptentParMusclePrincipal() {
        let series = [SerieFaite(exercice: "squat", quantite: 8, chargeKg: 40),
                      SerieFaite(exercice: "squat", quantite: 8, chargeKg: 40),
                      SerieFaite(exercice: "tirage", quantite: 10, chargeKg: 20),
                      SerieFaite(exercice: "squat", quantite: 0, chargeKg: 40),
                      SerieFaite(exercice: "inconnu", quantite: 5)]
        let m = CarnetDeForce.seriesParMuscle(series)
        XCTAssertEqual(m[.quadriceps], 2, "Une série à zéro n'a pas été faite")
        XCTAssertEqual(m[.fessiers], 2)
        XCTAssertEqual(m[.dos], 1)
        XCTAssertNil(m[.pectoraux])
    }

    func testLesNiveauxDeLaCarte() {
        XCTAssertEqual([0, 1, 4, 5, 9, 10, 30].map { CarnetDeForce.niveau(series: $0) }, [0, 1, 1, 2, 2, 3, 3])
    }

    func testLesSeriesSeRegroupentParExerciceDansLOrdre() {
        let series = [SerieFaite(exercice: "tirage", quantite: 10), SerieFaite(exercice: "squat", quantite: 8),
                      SerieFaite(exercice: "tirage", quantite: 9)]
        let g = CarnetDeForce.parExercice(series)
        XCTAssertEqual(g.map { $0.exercice.id }, ["tirage", "squat"])
        XCTAssertEqual(g.first?.series.map(\.quantite), [10, 9])
    }

    // MARK: - La saisie

    func testLaSaisieDevientDesSeriesFaites() {
        let lignes = [
            CarnetDeForceSection.Ligne(exercice: CarnetDeForce.squat,
                                       series: [.init(quantite: 8, charge: "42,5"), .init(quantite: 0, charge: "40")],
                                       objectif: 8),
            CarnetDeForceSection.Ligne(exercice: CarnetDeForce.gainage,
                                       series: [.init(quantite: 45, charge: "12")], objectif: 45),
        ]
        let faites = CarnetDeForceSection.seriesFaites(lignes)
        XCTAssertEqual(faites, [SerieFaite(exercice: "squat", quantite: 8, chargeKg: 42.5),
                                SerieFaite(exercice: "gainage", quantite: 45, chargeKg: nil)])
    }

    func testUneChargeAberranteOuVideNEstPasUneCharge() {
        XCTAssertNil(CarnetDeForceSection.lireCharge(""))
        XCTAssertNil(CarnetDeForceSection.lireCharge("4000"))
        XCTAssertEqual(CarnetDeForceSection.lireCharge("17.5"), 17.5)
    }

    func testLesLignesPrevuesPortentLaChargeProposee() {
        let precedentes = [seance(lundi, [8, 8, 8, 8], charge: 40)]
        let lignes = CarnetDeForceSection.lignesPrevues(pour: .hyroxForceJambes, phase: .base,
                                                        precedentes: precedentes, aujourdhui: lundi + jour)
        XCTAssertEqual(lignes.first?.series.count, 4)
        XCTAssertEqual(lignes.first?.series.first?.charge, "42.5".replacingOccurrences(of: ".", with: Locale.current.decimalSeparator ?? "."))
    }

    func testUneSerieSansCleSeDecode() throws {
        let s = try JSONDecoder().decode(SerieFaite.self, from: Data("{}".utf8))
        XCTAssertEqual(s.quantite, 0)
        XCTAssertNil(s.chargeKg)
    }
}
