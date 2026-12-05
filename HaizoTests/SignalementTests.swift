import XCTest
@testable import Haizo

/// SIGNALER UN PROBLÈME, ET PAS DE DEMANDE D'AVIS APRÈS UNE COURSE RATÉE (chantier 12 du check-up).
///
/// Ce qui se vérifie sans appareil : ce que le message emporte (et surtout ce qu'il n'emporte pas,
/// le tracé), le lien de courriel, et la règle qui écarte la demande d'avis.
final class SignalementTests: XCTestCase {

    private func sortie(km: Double = 8.2, secondes: Int = 2_700, discipline: Discipline = .run,
                        route: [RunRecord.RoutePoint] = [], sante: UUID? = nil) -> RunRecord {
        RunRecord(date: Date(timeIntervalSince1970: 1_796_000_000), title: "Footing", distanceKm: km,
                  durationSeconds: secondes, avgPace: "5:29", avgHeartRate: 150, kcal: 600,
                  route: route, healthWorkoutID: sante, discipline: discipline)
    }

    private let trace: [RunRecord.RoutePoint] = [
        .init(lat: 48.856613, lng: 2.352222), .init(lat: 48.857001, lng: 2.353117),
        .init(lat: 48.858402, lng: 2.354981),
    ]

    // MARK: - Ce que le message emporte

    func testLeCorpsPorteLaVersionLAppareilEtLEcran() {
        let corps = Signalement.corps(ecran: .finDeCourse, contexte: ["Source : GPS"],
                                      version: "3.4", build: "301", systeme: "18.2",
                                      appareil: "iPhone15,2", langue: "fr_FR")
        XCTAssertTrue(corps.contains("Écran : fin de course"))
        XCTAssertTrue(corps.contains("Source : GPS"))
        XCTAssertTrue(corps.contains("Version 3.4 (301) · iOS 18.2 · iPhone15,2 · fr_FR"))
    }

    func testLaPlaceDuRecitVientAvantLeDiagnostic() throws {
        let corps = Signalement.corps(ecran: .reglages, contexte: [],
                                      version: "3.4", build: "301", systeme: "18.2",
                                      appareil: "iPhone15,2", langue: "fr_FR")
        let separateur = try XCTUnwrap(corps.range(of: "---"))
        let version = try XCTUnwrap(corps.range(of: "Version 3.4"))
        XCTAssertLessThan(separateur.lowerBound, version.lowerBound,
                          "la personne écrit d'abord, le diagnostic suit sous le trait")
    }

    func testLeContexteNeContientJamaisUnPointDuTrace() {
        let lignes = Signalement.contexte(de: sortie(route: trace), incident: .signalGPSDegrade)
        let texte = lignes.joined(separator: "\n")
        for point in trace {
            XCTAssertFalse(texte.contains(String(point.lat)), "latitude dans le signalement")
            XCTAssertFalse(texte.contains(String(point.lng)), "longitude dans le signalement")
        }
        XCTAssertFalse(texte.contains("48.85"))
        XCTAssertFalse(texte.contains("2.35"))
        XCTAssertTrue(texte.contains("GPS du téléphone (3 points)"), "le nombre de points, pas les points")
    }

    func testLeContexteDitLaSourceEtLIncident() {
        let sante = Signalement.contexte(de: sortie(sante: UUID()), incident: nil)
        XCTAssertTrue(sante.contains("Source : Apple Santé"))
        XCTAssertFalse(sante.contains { $0.contains("Récupérée") || $0.contains("GPS dégradé") })

        let recuperee = Signalement.contexte(de: sortie(), incident: .recuperee)
        XCTAssertTrue(recuperee.contains("Source : sans tracé (montre ou saisie)"))
        XCTAssertTrue(recuperee.contains(Signalement.Incident.recuperee.description))

        let degradee = Signalement.contexte(de: sortie(route: trace), incident: .signalGPSDegrade)
        XCTAssertTrue(degradee.contains(Signalement.Incident.signalGPSDegrade.description))
        XCTAssertTrue(degradee.contains("Discipline run · 8.20 km · 2700 s"))
    }

    func testLeLienEstUnCourrielALAdresseDeContact() throws {
        let url = try XCTUnwrap(Signalement.lien(ecran: .sortie, corps: "Ce qui s'est passé :\nla distance & le chrono"))
        XCTAssertEqual(url.scheme, "mailto")
        let composants = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(composants.path, Liens.adresseDeContact)
        let items = Dictionary(uniqueKeysWithValues: (composants.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(items["subject"], "Haizo · problème · sortie")
        XCTAssertEqual(items["body"], "Ce qui s'est passé :\nla distance & le chrono",
                       "le corps revient intact, esperluette comprise")
    }

    // MARK: - Pas de demande d'avis après une course ratée

    func testUneBonneSortieAutoriseLaDemande() {
        XCTAssertTrue(AppState.sortieSansIncident(sortie(), incident: nil))
    }

    func testUneSortieAZeroKilometreNeDemandeRien() {
        XCTAssertFalse(AppState.sortieSansIncident(sortie(km: 0), incident: nil),
                       "position approximative : la course a duré, la distance est restée à zéro")
        XCTAssertFalse(AppState.sortieSansIncident(sortie(km: 0.6), incident: nil))
    }

    func testUneSortieTropCourteNeDemandeRien() {
        XCTAssertFalse(AppState.sortieSansIncident(sortie(km: 1.2, secondes: 240), incident: nil),
                       "quatre minutes : un départ avorté, pas une sortie")
    }

    func testUneSortieAvecIncidentNeDemandeRien() {
        XCTAssertFalse(AppState.sortieSansIncident(sortie(), incident: .recuperee))
        XCTAssertFalse(AppState.sortieSansIncident(sortie(), incident: .signalGPSDegrade))
    }

    func testUneNageSeJugeASaDureeSeule() {
        XCTAssertTrue(AppState.sortieSansIncident(sortie(km: 0, secondes: 1_800, discipline: .swim), incident: nil),
                      "une nage peut ne porter aucune distance")
        XCTAssertFalse(AppState.sortieSansIncident(sortie(km: 0, secondes: 300, discipline: .swim), incident: nil))
    }

    func testLesSeuilsSontAuBord() {
        let seuil = AppState.dureeMinimaleAvantUnAvis
        XCTAssertTrue(AppState.sortieSansIncident(sortie(km: AppState.distanceMinimaleAvantUnAvis, secondes: seuil),
                                                  incident: nil))
        XCTAssertFalse(AppState.sortieSansIncident(sortie(km: AppState.distanceMinimaleAvantUnAvis, secondes: seuil - 1),
                                                   incident: nil))
    }
}
