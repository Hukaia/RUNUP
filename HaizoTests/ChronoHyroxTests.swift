import XCTest
@testable import Haizo

/// LE CHRONO HYROX (28 décembre 2026) : les étapes et leurs cibles, la machine à étapes, le bilan.
final class ChronoHyroxTests: XCTestCase {

    /// La course compromise du bloc spécifique, premier palier : cinq tours, SkiErg, sled push,
    /// sled pull, burpee broad jumps, rameur, aux trois quarts, à la charge de course.
    private func compromise(phase: PhaseHyrox = .specifique, pace: String = "5:30") -> WorkoutSession {
        WorkoutSession(title: "Course compromise 5 × 1 km", subtitle: "", durationMinutes: 55,
                       pace: pace, zone: "Z3-4", kind: .hyroxCourseCompromise,
                       intervals: IntervalStructure(reps: 5, repMeters: 1000),
                       phaseHyrox: phase, palierHyrox: 0)
    }

    private func chrono(_ seance: WorkoutSession? = nil, materiel: MaterielHyrox = .salleHyrox,
                        objectif: Int? = nil) throws -> ChronoHyrox {
        try XCTUnwrap(ChronoHyrox.pour(seance: seance ?? compromise(), division: .femmes,
                                       materiel: materiel, objectifSecondes: objectif))
    }

    // MARK: - Les étapes

    func testLaSeanceSeCourtCommeLEpreuve() throws {
        let c = try chrono()
        XCTAssertEqual(c.tours, 5)
        XCTAssertEqual(c.etapes.count, 15)
        XCTAssertEqual(c.etapes.prefix(3).map(\.genre), [.course, .roxzone, .station])
        XCTAssertEqual(c.etapes.filter { $0.genre == .station }.compactMap(\.station),
                       [.skiErg, .sledPush, .sledPull, .burpeeBroadJumps, .rameur])
        XCTAssertEqual(c.etapes[5].allers, 3, "le sled push aux trois quarts, c'est trois allers")
        XCTAssertTrue(c.etapes[2].detail.contains("750"), c.etapes[2].detail)
        XCTAssertTrue(c.etapes[5].detail.contains("102"), "la charge de la division Femmes : \(c.etapes[5].detail)")
    }

    func testUneAutreSeanceNeSeSuitPas() {
        let footing = WorkoutSession(title: "Footing", subtitle: "", durationMinutes: 40, pace: "6:00",
                                     zone: "Z2", kind: .hyroxBaseFooting)
        XCTAssertNil(ChronoHyrox.pour(seance: footing, division: .femmes, materiel: .salleHyrox, objectifSecondes: nil))
    }

    // MARK: - Les cibles

    /// Calculées à la main depuis les médianes de Paris 2025 (voir `RepartitionHyrox`).
    func testLesCiblesViennentDeLAllureEtDesMedianes() throws {
        let c = try chrono()
        XCTAssertEqual(c.etapes[0].cibleSecondes, 330, "1 km à 5:30")
        // Le huitième de la Roxzone médiane des femmes : 436 s / 8.
        XCTAssertEqual(c.etapes[1].cibleSecondes, 55)
        // SkiErg : 267 / 2287 des 2529 s de stations, aux trois quarts.
        XCTAssertEqual(c.etapes[2].cibleSecondes, 221)
    }

    func testUnObjectifPlusRapideResserreLesStations() throws {
        let mediane = RepartitionHyrox.femmes.total
        let c = try chrono(objectif: Int(Double(mediane) * 0.9))
        XCTAssertEqual(c.etapes[2].cibleSecondes, 199)
        XCTAssertEqual(c.etapes[0].cibleSecondes, 330, "la course garde l'allure du plan")
    }

    func testUneStationRemplaceeNAPasDeCible() throws {
        let c = try chrono(materiel: .maison)
        let sled = try XCTUnwrap(c.etapes.first { $0.station == .sledPush && $0.genre == .station })
        XCTAssertNil(sled.cibleSecondes, "une cible du sled pour un autre geste ne voudrait rien dire")
        XCTAssertNil(sled.allers)
        // Le témoin : le burpee broad jump ne se remplace jamais, il garde sa cible.
        XCTAssertNotNil(c.etapes.first { $0.station == .burpeeBroadJumps && $0.genre == .station }?.cibleSecondes)
    }

    func testUneSeanceFacileSeMesureSansCible() throws {
        let c = try chrono(compromise(phase: .base))
        XCTAssertFalse(c.avecCibles)
        XCTAssertTrue(c.etapes.allSatisfy { $0.cibleSecondes == nil })
    }

    // MARK: - La machine à étapes

    func testLaSeanceAvanceAuGPSPuisAuToucher() throws {
        var s = SuiviHyrox(chrono: try chrono())
        s.demarrer(ecoule: 0, distanceKm: 0)
        XCTAssertFalse(s.avancer(ecoule: 120, distanceKm: 0.4))
        XCTAssertEqual(s.metresRestants(distanceKm: 0.4), 600)
        XCTAssertTrue(s.avancer(ecoule: 326, distanceKm: 1.0), "le kilomètre couvert ferme la course")
        XCTAssertEqual(s.etapeEnCours?.genre, .roxzone, "la Roxzone part toute seule")
        // Toucher « Station finie » en Roxzone ne fait rien : il faut d'abord la commencer.
        s.finirLaStation(ecoule: 340, distanceKm: 1.0)
        XCTAssertEqual(s.etapeEnCours?.genre, .roxzone)
        s.commencerLaStation(ecoule: 350, distanceKm: 1.02)
        XCTAssertEqual(s.etapeEnCours?.genre, .station)
        s.finirLaStation(ecoule: 560, distanceKm: 1.02)
        XCTAssertEqual(s.etapeEnCours?.genre, .course)
        XCTAssertEqual(s.tour, 2)
        // La course 2 part de la distance de fin de station, pas de zéro.
        XCTAssertFalse(s.avancer(ecoule: 600, distanceKm: 1.5))
        s.finirLaCourse(ecoule: 700, distanceKm: 1.6)   // en salle : « Kilomètre fait »
        let r = s.releve
        XCTAssertEqual(r.prefix(4).map(\.secondes), [326, 24, 210, 140])
        XCTAssertEqual(r.filter(\.faite).count, 4)
        XCTAssertEqual(r.count, 15, "les étapes pas faites sont enregistrées aussi")
    }

    func testLesAllersDuSledSeComptentSansDepasser() throws {
        var s = SuiviHyrox(chrono: try chrono())
        s.demarrer(ecoule: 0, distanceKm: 0)
        s.finirLaCourse(ecoule: 300, distanceKm: 1)
        s.commencerLaStation(ecoule: 330, distanceKm: 1)
        s.finirLaStation(ecoule: 550, distanceKm: 1)        // SkiErg
        s.finirLaCourse(ecoule: 880, distanceKm: 2)
        s.commencerLaStation(ecoule: 900, distanceKm: 2)    // sled push, trois allers
        XCTAssertEqual(s.allerEnCours, 1)
        for _ in 0..<5 { s.allerSuivant() }
        XCTAssertEqual(s.allerEnCours, 3)
        s.finirLaStation(ecoule: 1040, distanceKm: 2)
        XCTAssertEqual(s.allerEnCours, 1, "la station suivante repart au premier aller")
    }

    // MARK: - Le bilan

    private func etape(_ genre: ChronoHyrox.Genre, _ secondes: Int, cible: Int?, station: ProgrammeHyrox.Station? = nil,
                       faite: Bool = true) -> TempsDEtape {
        TempsDEtape(genre: genre, station: station?.rawValue, libelle: station?.nom ?? "Course",
                    secondes: secondes, cibleSecondes: cible, faite: faite)
    }

    func testToutALaCibleFait100() {
        let b = BilanHyrox(etapes: [etape(.course, 330, cible: 330), etape(.roxzone, 50, cible: 55),
                                    etape(.station, 200, cible: 221, station: .skiErg)])
        XCTAssertEqual(b.note, 100, "plus vite que la cible ne rapporte pas plus, et ne coûte rien")
        XCTAssertEqual(b.niveau, .bienTenue)
    }

    /// Une station deux fois plus longue que sa cible rapporte la moitié de son poids ; une étape
    /// pas faite ne rapporte rien.
    func testLaNotePeseChaqueEtapeParSaCible() {
        let b = BilanHyrox(etapes: [etape(.course, 300, cible: 300),
                                    etape(.station, 400, cible: 200, station: .sledPush),
                                    etape(.course, 0, cible: 300, faite: false)])
        // (300 + 200 × 0,5 + 0) / 800 = 50 %.
        XCTAssertEqual(b.note, 50)
        XCTAssertEqual(b.totalSecondes, 700)
    }

    func testSansCibleIlNYAPasDeNote() {
        let b = BilanHyrox(etapes: [etape(.course, 360, cible: nil), etape(.station, 200, cible: nil, station: .rameur)])
        XCTAssertNil(b.note)
        XCTAssertNil(b.plusGrossePerte)
    }

    func testLaPlusGrossePerteEtLaStationEnRetard() {
        let b = BilanHyrox(etapes: [
            etape(.course, 340, cible: 330), etape(.roxzone, 140, cible: 55, station: .sledPush),
            etape(.station, 180, cible: 168, station: .sledPush),
            etape(.course, 345, cible: 330), etape(.roxzone, 120, cible: 55, station: .sledPull),
            etape(.station, 290, cible: 239, station: .sledPull),
        ])
        XCTAssertEqual(b.ecartDeRoxzone, 150)
        XCTAssertEqual(b.plusGrossePerte, .transitions(150))
        XCTAssertTrue(b.transitionsADerape)
        // Sled pull : +51 s sur 239 (21 %) ; sled push : +12 s, sous le seuil de 15 s.
        XCTAssertEqual(b.stationEnRetard, .sledPull)
    }

    /// Le témoin des seuils : un léger retard n'est ni une perte ni une station à renforcer.
    func testUnLegerRetardNeDeclencheRien() {
        let b = BilanHyrox(etapes: [etape(.course, 335, cible: 330), etape(.roxzone, 60, cible: 55, station: .skiErg),
                                    etape(.station, 228, cible: 221, station: .skiErg)])
        XCTAssertNil(b.plusGrossePerte)
        XCTAssertNil(b.stationEnRetard)
        XCTAssertFalse(b.transitionsADerape)
    }

    func testUnReleveSansSesClesSeRelit() throws {
        let e = try JSONDecoder().decode(TempsDEtape.self, from: Data(#"{"genre":"inconnu"}"#.utf8))
        XCTAssertEqual(e.genre, .course)
        XCTAssertFalse(e.faite)
        let complet = etape(.station, 200, cible: 221, station: .skiErg)
        XCTAssertEqual(try JSONDecoder().decode(TempsDEtape.self, from: JSONEncoder().encode(complet)), complet)
    }

    // MARK: - Ce que le plan en fait

    func testLAjustementSuitLeBilanEtSaFenetre() {
        let b = BilanHyrox(etapes: [
            etape(.course, 340, cible: 330), etape(.roxzone, 140, cible: 55, station: .sledPull),
            etape(.station, 290, cible: 239, station: .sledPull),
        ])
        let a = AjustementHyrox.depuis(b, semaine: 5)
        XCTAssertTrue(a.transitions)
        XCTAssertEqual(a.station, .sledPull)
        XCTAssertFalse(a.transitionsPour(semaine: 5), "pas la semaine de la séance")
        XCTAssertTrue(a.transitionsPour(semaine: 6))
        XCTAssertFalse(a.transitionsPour(semaine: 7), "seulement la course compromise qui suit")
        XCTAssertNil(a.stationPour(semaine: 5))
        XCTAssertEqual(a.stationPour(semaine: 6), .sledPull)
        XCTAssertEqual(a.stationPour(semaine: 8), .sledPull)
        XCTAssertNil(a.stationPour(semaine: 9))
    }

    /// Un circuit désigne une station en retard, mais ne touche ni aux transitions ni à une station
    /// déjà désignée quand il n'en trouve aucune.
    func testUnCircuitNeReecritQueLaStation() {
        let compromise = BilanHyrox(etapes: [
            etape(.course, 340, cible: 330), etape(.roxzone, 140, cible: 55, station: .sledPull),
            etape(.station, 290, cible: 239, station: .sledPull),
        ])
        let avant = AjustementHyrox.depuis(compromise, semaine: 5)
        // Un circuit sans retard, ses passages en dérapage : rien ne change.
        let calme = BilanHyrox(etapes: [
            etape(.roxzone, 90, cible: 30, station: .rameur), etape(.station, 200, cible: 200, station: .rameur),
        ])
        XCTAssertEqual(AjustementHyrox.apres(calme, semaine: 6, circuit: true, precedent: avant), avant)
        XCTAssertNil(AjustementHyrox.apres(calme, semaine: 6, circuit: true, precedent: nil))
        // Un circuit qui trouve une station en retard la désigne, sans inventer de transitions.
        let lent = BilanHyrox(etapes: [
            etape(.roxzone, 90, cible: 30, station: .wallBalls), etape(.station, 300, cible: 240, station: .wallBalls),
        ])
        let apres = AjustementHyrox.apres(lent, semaine: 6, circuit: true, precedent: avant)
        XCTAssertEqual(apres?.station, .wallBalls)
        XCTAssertEqual(apres?.semaine, 6)
        XCTAssertEqual(apres?.transitions, false, "la consigne d'une autre semaine ne se reporte pas")
        // Dans la même semaine, la consigne des transitions de la course compromise est gardée.
        XCTAssertEqual(AjustementHyrox.apres(lent, semaine: 5, circuit: true, precedent: avant)?.transitions, true)
        // TÉMOIN : une course compromise remplace l'ajustement, comme avant.
        XCTAssertEqual(AjustementHyrox.apres(calme, semaine: 6, circuit: false, precedent: avant),
                       AjustementHyrox.depuis(calme, semaine: 6))
    }

    func testUnCircuitInclutLaStationARenforcerSansRienRetirer() {
        let sans = ProgrammeHyrox.circuit(phase: .specifique, palier: 0)
        let absente = ProgrammeHyrox.Station.allCases.first { !sans.stations.contains($0) }!
        let avec = ProgrammeHyrox.circuit(phase: .specifique, palier: 0, renforcer: absente)
        XCTAssertEqual(Set(avec.stations), Set(sans.stations + [absente]))
        // Le témoin : une station déjà dans la rotation ne change rien.
        XCTAssertEqual(ProgrammeHyrox.circuit(phase: .specifique, palier: 0, renforcer: sans.stations[0]), sans)
    }

    // MARK: - Le circuit de stations

    private func circuit(phase: PhaseHyrox = .specifique) -> WorkoutSession {
        WorkoutSession(title: "Circuit de stations", subtitle: "", durationMinutes: 50, pace: "5:30",
                       zone: "Z3-4", kind: .hyroxCircuitStations, phaseHyrox: phase, palierHyrox: 0)
    }

    /// Bloc spécifique, premier palier : trois tours de 600 m et de quatre stations, 60 s de repos.
    func testLeCircuitSeSuitTourParTour() throws {
        let c = try chrono(circuit())
        let format = ProgrammeHyrox.circuit(phase: .specifique, palier: 0)
        XCTAssertEqual(c.tours, format.tours)
        let parTour = 1 + 2 * format.stations.count
        XCTAssertEqual(c.etapes.count, format.tours * parTour + (format.tours - 1), "un repos entre deux tours, pas après le dernier")
        XCTAssertEqual(c.etapes[0].metres, format.courseM)
        XCTAssertEqual(c.etapes[0].cibleSecondes, Int((330.0 * Double(format.courseM) / 1000).rounded()))
        XCTAssertEqual(c.etapes[1].genre, .roxzone)
        XCTAssertEqual(c.etapes[1].cibleSecondes, ChronoHyrox.passageDeCircuit)
        let repos = try XCTUnwrap(c.etapes.first { $0.genre == .repos })
        XCTAssertEqual(repos.duree, format.reposSecondes)
        XCTAssertEqual(c.etapes[parTour].genre, .repos)
        XCTAssertEqual(c.etapes[parTour + 1].tour, 2)
        XCTAssertEqual(c.etapes.last?.genre, .station)
    }

    func testLeReposSeTermineSeulOuDUnToucher() throws {
        var s = SuiviHyrox(chrono: try chrono(circuit()))
        s.demarrer(ecoule: 0, distanceKm: 0)
        // Un tour entier, au toucher.
        var t = 0.0
        s.finirLaCourse(ecoule: t + 200, distanceKm: 0.6); t += 200
        // Borné : si le repos disparaissait, la boucle tournerait sans fin au lieu d'échouer.
        for _ in 0..<8 where s.etapeEnCours?.genre == .roxzone {
            t += 30; s.commencerLaStation(ecoule: t, distanceKm: 0.6)
            t += 60; s.finirLaStation(ecoule: t, distanceKm: 0.6)
        }
        XCTAssertEqual(s.reposRestant(a: t + 20), 40)
        XCTAssertFalse(s.avancer(ecoule: t + 59, distanceKm: 0.6))
        XCTAssertTrue(s.avancer(ecoule: t + 60, distanceKm: 0.6), "le repos fini, la course suivante part")
        XCTAssertEqual(s.etapeEnCours?.genre, .course)
        XCTAssertEqual(s.tour, 2)
        // Le repos du tour 2, passé d'un toucher.
        t += 60
        s.finirLaCourse(ecoule: t + 200, distanceKm: 1.2); t += 200
        // Borné : si le repos disparaissait, la boucle tournerait sans fin au lieu d'échouer.
        for _ in 0..<8 where s.etapeEnCours?.genre == .roxzone {
            t += 30; s.commencerLaStation(ecoule: t, distanceKm: 1.2)
            t += 60; s.finirLaStation(ecoule: t, distanceKm: 1.2)
        }
        s.passerLeRepos(ecoule: t + 5, distanceKm: 1.2)
        XCTAssertEqual(s.etapeEnCours?.genre, .course)
        XCTAssertEqual(s.tour, 3)
    }

    /// Le repos n'est ni une ligne du tableau ni une perte : il est prescrit, pas couru.
    func testLeReposNeCompteNiDansLeTableauNiDansLaNote() {
        let b = BilanHyrox(etapes: [
            etape(.course, 198, cible: 198), etape(.station, 60, cible: 60, station: .skiErg),
            TempsDEtape(genre: .repos, station: nil, libelle: "Repos", secondes: 600, cibleSecondes: nil, faite: true),
        ])
        XCTAssertEqual(b.lignes.count, 2)
        XCTAssertEqual(b.note, 100)
        XCTAssertNil(b.plusGrossePerte)
    }

    func testUnCircuitFacileSeMesureSansCible() throws {
        let c = try chrono(circuit(phase: .base))
        XCTAssertFalse(c.avecCibles)
        XCTAssertTrue(c.etapes.allSatisfy { $0.cibleSecondes == nil })
    }
}
