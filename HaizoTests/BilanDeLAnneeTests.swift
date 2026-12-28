import XCTest
@testable import Haizo

/// TON ANNÉE (28 décembre 2026). La règle est en tête de `BilanDeLAnnee`.
final class BilanDeLAnneeTests: XCTestCase {

    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC") ?? .current
        return c
    }()

    private func date(_ a: Int, _ m: Int, _ j: Int, _ h: Int = 7) -> Date {
        cal.date(from: DateComponents(year: a, month: m, day: j, hour: h)) ?? .distantPast
    }

    private func sortie(_ d: Date, _ km: Double, _ discipline: Discipline = .run, denivele: Int = 0,
                        efforts: EffortsDeLaSortie? = nil) -> BilanDeLAnnee.Sortie {
        BilanDeLAnnee.Sortie(date: d, discipline: discipline, km: km, secondes: Int(km * 330),
                             denivele: denivele, efforts: efforts)
    }

    private var maintenant: Date { date(2026, 12, 28, 12) }

    func testSousTroisSortiesIlNYAPasDeBilan() {
        let deux = [sortie(date(2026, 3, 2), 5), sortie(date(2026, 3, 4), 6)]
        XCTAssertNil(BilanDeLAnnee.calculer(deux, annee: 2026, maintenant: maintenant, calendrier: cal))
    }

    func testLeVolumeNeCompteQueLAnneeEtJusquAMaintenant() throws {
        let toutes = [
            sortie(date(2025, 12, 30), 50),
            sortie(date(2026, 1, 5), 10),
            sortie(date(2026, 1, 5, 18), 4, .bike),
            sortie(date(2026, 6, 10), 12, denivele: 120),
            sortie(date(2026, 12, 30), 99),
        ]
        let b = try XCTUnwrap(BilanDeLAnnee.calculer(toutes, annee: 2026, maintenant: maintenant, calendrier: cal))
        XCTAssertEqual(b.sorties, 3)
        XCTAssertEqual(b.km, 26, accuracy: 0.001)
        XCTAssertEqual(b.denivele, 120)
        XCTAssertEqual(b.joursActifs, 2, "Deux sorties le même jour font un jour actif")
        XCTAssertEqual(b.parts.first?.discipline, .run)
        XCTAssertEqual(b.plusLongueKm, 12)
    }

    func testLaPlusLongueEtLeMoisLePlusFortGardentLePremierAEgalite() throws {
        let toutes = [sortie(date(2026, 2, 2), 10), sortie(date(2026, 3, 2), 10), sortie(date(2026, 3, 9), 0.5)]
        let b = try XCTUnwrap(BilanDeLAnnee.calculer(toutes, annee: 2026, maintenant: maintenant, calendrier: cal))
        XCTAssertEqual(b.plusLongueDate, date(2026, 2, 2))
        XCTAssertEqual(b.moisLePlusFort, 3)
        XCTAssertEqual(b.kmDuMoisLePlusFort, 10.5, accuracy: 0.001)
        XCTAssertEqual(b.kmDeLaSemaineLaPlusForte, 10, accuracy: 0.001)
        XCTAssertEqual(b.semaineLaPlusForte, cal.startOfDay(for: date(2026, 2, 2)), "Lundi 2 février : la première des deux")
    }

    /// Trois lundis qui se suivent, un trou, puis un quatrième : trois semaines d'affilée.
    func testLesSemainesDAffileeSArretentAuPremierTrou() throws {
        let toutes = [date(2026, 3, 2), date(2026, 3, 11), date(2026, 3, 22), date(2026, 4, 6)].map { sortie($0, 5) }
        let b = try XCTUnwrap(BilanDeLAnnee.calculer(toutes, annee: 2026, maintenant: maintenant, calendrier: cal))
        XCTAssertEqual(b.semainesDAffilee, 3)
    }

    func testLeMomentEtLeProfilLeveTot() throws {
        let toutes = [date(2026, 3, 2, 6), date(2026, 3, 4, 7), date(2026, 3, 6, 19)].map { sortie($0, 5) }
        let b = try XCTUnwrap(BilanDeLAnnee.calculer(toutes, annee: 2026, maintenant: maintenant, calendrier: cal))
        XCTAssertEqual(b.moment, .matin)
        XCTAssertEqual(b.profil, .leveTot)
    }

    func testLeProfilDesSommetsPasseAvantLesAutres() throws {
        let toutes = (0..<10).map { sortie(date(2026, 3, 2 + $0, 6), 12, .trail, denivele: 250) }
        let b = try XCTUnwrap(BilanDeLAnnee.calculer(toutes, annee: 2026, maintenant: maintenant, calendrier: cal))
        XCTAssertEqual(b.profil, .sommets)
        // Le nombre s'écrit selon la langue (« 2 500 », « 2,500 ») : on ne garde que les chiffres.
        let chiffres = b.phraseDuProfil.filter(\.isNumber)
        XCTAssertTrue(chiffres.contains("2500"), b.phraseDuProfil)
    }

    func testSansRegleParticuliereLeProfilEstPasAPas() throws {
        let toutes = [date(2026, 3, 2, 12), date(2026, 5, 4, 15), date(2026, 8, 6, 12)].map { sortie($0, 5) }
        let b = try XCTUnwrap(BilanDeLAnnee.calculer(toutes, annee: 2026, maintenant: maintenant, calendrier: cal))
        XCTAssertEqual(b.profil, .pasAPas)
    }

    /// Les records se comptent face à TOUT ce qui précède, années passées comprises.
    func testLesRecordsBattusSeComptentFaceAuxAnneesPassees() throws {
        let toutes = [
            sortie(date(2025, 5, 1), 5, efforts: EffortsDeLaSortie([.cinqKm: 1_400])),
            sortie(date(2026, 3, 2), 5, efforts: EffortsDeLaSortie([.cinqKm: 1_450])),
            sortie(date(2026, 4, 2), 5, efforts: EffortsDeLaSortie([.cinqKm: 1_390])),
            sortie(date(2026, 5, 2), 5, efforts: EffortsDeLaSortie([.cinqKm: 1_380])),
        ]
        let b = try XCTUnwrap(BilanDeLAnnee.calculer(toutes, annee: 2026, maintenant: maintenant, calendrier: cal))
        XCTAssertEqual(b.recordsBattus, 2, "1 450 ne bat pas le 1 400 de 2025 ; 1 390 et 1 380 si")
        XCTAssertEqual(b.meilleursDeLAnnee[.cinqKm]?.secondes, 1_380)
    }

    /// L'année d'avant, à la même date : en cours d'année, on compare ce qui est comparable.
    func testLEvolutionSeLitALaMemeDateLAnneeDAvant() throws {
        let toutes = [
            sortie(date(2025, 3, 1), 100),
            sortie(date(2025, 11, 1), 900),
            sortie(date(2026, 3, 2), 50), sortie(date(2026, 3, 4), 50), sortie(date(2026, 3, 6), 50),
        ]
        let enJuin = date(2026, 6, 30)
        let b = try XCTUnwrap(BilanDeLAnnee.calculer(toutes, annee: 2026, maintenant: enJuin, calendrier: cal))
        XCTAssertEqual(b.kmAnneePrecedente ?? -1, 100, accuracy: 0.001)
        XCTAssertEqual(b.evolutionEnPourcent, 50)
    }

    func testLAnneePresenteeResteLaPrecedenteLesQuinzePremiersJoursDeJanvier() {
        XCTAssertEqual(BilanDeLAnnee.anneePresentee(maintenant: date(2027, 1, 10), calendrier: cal), 2026)
        XCTAssertEqual(BilanDeLAnnee.anneePresentee(maintenant: date(2027, 1, 16), calendrier: cal), 2027)
        XCTAssertEqual(BilanDeLAnnee.anneePresentee(maintenant: date(2026, 12, 28), calendrier: cal), 2026)
    }

    func testLesPagesSansMatiereNExistentPas() throws {
        let seule = [date(2026, 3, 2), date(2026, 3, 4), date(2026, 3, 6)].map { sortie($0, 5) }
        let b = try XCTUnwrap(BilanDeLAnnee.calculer(seule, annee: 2026, maintenant: maintenant, calendrier: cal))
        XCTAssertEqual(PageDuBilan.genres(pour: b), [.couverture, .volume, .regularite, .profil])
    }
}
