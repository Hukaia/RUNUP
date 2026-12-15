import XCTest
@testable import Haizo

/// L'affiche de la course qui se construit. Voir `AfficheDeLaCourse`.
final class AfficheDeLaCourseTests: XCTestCase {

    private var calendrier: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }

    /// Lundi 7 décembre 2026, à midi.
    private func jour(_ decalage: Int, heure: Int = 12) -> Date {
        let lundi = calendrier.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: heure))!
        return calendrier.date(byAdding: .day, value: decalage, to: lundi)!
    }

    /// Deux semaines de plan, du lundi 7 au dimanche 20, courses le mardi, le jeudi et le samedi.
    private func jours(activites: [Int], aujourdhui: Int) -> [AfficheDeLaCourse.Jour] {
        AfficheDeLaCourse.jours(debut: jour(0), course: jour(13), joursDeCourse: [1, 3, 5],
                                activites: activites.map { jour($0, heure: 7) },
                                maintenant: jour(aujourdhui, heure: 20), calendrier: calendrier)
    }

    func testUnJourParCaseDuPremierJourALaCourse() {
        XCTAssertEqual(jours(activites: [], aujourdhui: 0).count, 14)
    }

    /// Une semaine tenue : tout est rempli, repos compris.
    func testUneSemaineTenueEstPleine() {
        let j = jours(activites: [1, 3, 5], aujourdhui: 9)
        XCTAssertEqual(Array(j[0..<7]), Array(repeating: .suivi, count: 7))
    }

    /// UNE SÉANCE DÉPLACÉE NE FAIT PAS DE FAUX TROU : jeudi vide, vendredi couru, semaine tenue.
    func testUneSeanceDeplaceeNeFaitPasDeTrou() {
        let j = jours(activites: [1, 4, 5], aujourdhui: 9)
        XCTAssertFalse(j[0..<7].contains(.manque), "\(j)")
    }

    /// Une séance manquée fait UN trou, sur le dernier jour de course sans activité de la semaine.
    func testUneSeanceManqueeFaitUnTrou() {
        let j = jours(activites: [1, 3], aujourdhui: 9)
        XCTAssertEqual(j[0..<7].filter { $0 == .manque }.count, 1)
        XCTAssertEqual(j[5], .manque, "le samedi, dernier jour de course de la semaine")
        XCTAssertEqual(j[6], .suivi, "le dimanche est un repos tenu")
    }

    /// Courir plus que prévu ne crée pas de « dette » : les trous ne passent pas sous zéro.
    func testCourirPlusNeFaitRienDeNegatif() {
        let j = jours(activites: [0, 1, 2, 3, 4, 5, 6], aujourdhui: 9)
        XCTAssertEqual(Array(j[0..<7]), Array(repeating: .suivi, count: 7))
    }

    /// Aujourd'hui attend tant qu'on n'a pas bougé ; demain et la suite sont à venir.
    func testAujourdhuiEtLaSuite() {
        let attente = jours(activites: [], aujourdhui: 9)
        XCTAssertEqual(attente[9], .aujourdhui)
        XCTAssertEqual(attente[10], .aVenir)
        XCTAssertEqual(attente[13], .aVenir)
        XCTAssertEqual(jours(activites: [9], aujourdhui: 9)[9], .suivi)
    }

    /// La semaine en cours ne compte que ses jours passés : lundi seul passé, pas de trou mardi.
    func testLaSemaineEnCoursNeCompteQueSesJoursPasses() {
        let j = jours(activites: [], aujourdhui: 8) // mardi de la deuxième semaine
        XCTAssertEqual(j[7], .suivi, "le lundi est un repos tenu")
        XCTAssertEqual(j[8], .aujourdhui)
    }

    /// UNE SÉANCE DÉPLACÉE DANS LA SEMAINE EN COURS ne fait pas de trou tant qu'il reste un jour
    /// sans séance pour la courir ; le trou se pose quand il n'en reste plus.
    func testLaSemaineEnCoursAttendLaSeanceDeplacee() {
        // Mercredi de la deuxième semaine : la séance de mardi a pu passer à aujourd'hui.
        XCTAssertEqual(jours(activites: [], aujourdhui: 9)[8], .suivi)
        XCTAssertEqual(jours(activites: [9], aujourdhui: 9)[8], .suivi, "rattrapée aujourd'hui")
        // Le dimanche, rien de couru de la semaine : une seule place reste (dimanche), deux trous.
        let dimanche = jours(activites: [], aujourdhui: 13)
        XCTAssertEqual(dimanche[7..<13].filter { $0 == .manque }.count, 2, "\(dimanche)")
        XCTAssertEqual(dimanche[12], .manque, "le samedi, dernier jour de course")
    }

    func testUnDebutApresLaCourseNeDonneRien() {
        XCTAssertTrue(AfficheDeLaCourse.jours(debut: jour(5), course: jour(0), joursDeCourse: [1],
                                              activites: [], maintenant: jour(0), calendrier: calendrier).isEmpty)
    }

    // MARK: - Le grand chiffre et le temps

    func testLEtiquette() {
        XCTAssertEqual(AfficheDeLaCourse.etiquette(objectif: .race, distanceKm: 42.195, formatTriathlon: nil), "42")
        XCTAssertEqual(AfficheDeLaCourse.etiquette(objectif: .race, distanceKm: 21.0975, formatTriathlon: nil), "21")
        XCTAssertEqual(AfficheDeLaCourse.etiquette(objectif: .hyrox, distanceKm: nil, formatTriathlon: nil), "8+8")
        XCTAssertEqual(AfficheDeLaCourse.etiquette(objectif: .triathlon, distanceKm: nil, formatTriathlon: .olympique), "M")
        XCTAssertNil(AfficheDeLaCourse.etiquette(objectif: .race, distanceKm: nil, formatTriathlon: nil),
                     "pas d'affiche plutôt qu'une affiche fausse")
    }

    func testLeChrono() {
        XCTAssertEqual(AfficheDeLaCourse.chrono(3 * 3600 + 58 * 60 + 12), "3:58:12")
        XCTAssertEqual(AfficheDeLaCourse.chrono(42 * 60 + 51), "42:51")
    }

    /// Le jour J couru, l'affiche passe en finisher avec le temps de la plus longue activité.
    func testLeJourJCouruDonneLeTemps() {
        let etat = AfficheDeLaCourse.etat(
            objectif: .race, dateDeCourse: jour(13), debut: jour(0), joursDeCourse: [1, 3, 5],
            nomDeLaDistance: "Marathon", distanceKm: 42.195, formatTriathlon: nil,
            activites: [(jour(13, heure: 7), 2.0, 900), (jour(13, heure: 9), 42.2, 14292)],
            maintenant: jour(14), calendrier: calendrier)
        XCTAssertEqual(etat?.temps, "3:58:12")
        XCTAssertEqual(etat?.nom, "Marathon")
        XCTAssertEqual(etat?.etiquette, "42")
    }

    func testSansDateDeCoursePasDAffiche() {
        XCTAssertNil(AfficheDeLaCourse.etat(
            objectif: .progress, dateDeCourse: jour(13), debut: jour(0), joursDeCourse: [1],
            nomDeLaDistance: "", distanceKm: 10, formatTriathlon: nil, activites: [],
            maintenant: jour(3), calendrier: calendrier))
    }

    // MARK: - La mosaïque

    /// Le texte se découpe en à peu près autant de cases que de jours, remplies de bas en haut.
    func testLaMosaiqueSuitLeNombreDeJours() throws {
        let grille = try XCTUnwrap(HZMosaique.grille("42", cible: 112))
        XCTAssertEqual(Double(grille.centres.count), 112, accuracy: 112 * 0.25, "\(grille.centres.count) cases")
        let ys = grille.centres.map(\.y)
        XCTAssertEqual(ys, ys.sorted(by: >), "du bas vers le haut")
    }

    func testChaqueCaseRepresenteUnJour() {
        XCTAssertEqual(HZMosaique.jour(deLaCase: 0, cases: 100, jours: 112), 0)
        XCTAssertEqual(HZMosaique.jour(deLaCase: 99, cases: 100, jours: 112), 111)
        XCTAssertEqual(HZMosaique.jour(deLaCase: 5, cases: 10, jours: 10), 5)
    }
}
