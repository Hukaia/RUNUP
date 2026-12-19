import XCTest
@testable import Haizo

/// L'alerte météo de la séance : ce qu'elle dit, quand elle part, et qu'elle ne se répète pas.
/// Voir `AlerteMeteo`.
final class AlerteMeteoTests: XCTestCase {

    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }()

    /// Un mardi : demain est le jour de la séance du soir.
    private var aujourdhui: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 22))! }
    private var demain: Date { cal.date(byAdding: .day, value: 1, to: aujourdhui)! }
    private func a(_ h: Int, minute: Int = 0, le jour: Date? = nil) -> Date {
        cal.date(bySettingHour: h, minute: minute, second: 0, of: jour ?? aujourdhui)!
    }

    /// Une journée de 6 h à 21 h, belle partout sauf ce qu'on y met.
    private func journee(_ jour: Date, pluie: [Int] = [], chancePluie: Double = 0.9,
                         temperature: Double = 12, vent: Double = 10, rafales: Double? = nil,
                         phenomene: WeatherAdvice.Phenomene? = nil, heuresDuPhenomene: [Int] = []) -> [WeatherAdvice.Hour] {
        (6...21).map { h in
            WeatherAdvice.Hour(date: cal.date(bySettingHour: h, minute: 0, second: 0, of: jour)!,
                               precipitationChance: pluie.contains(h) ? chancePluie : 0.05,
                               precipitationIntensity: pluie.contains(h) ? 2 : 0,
                               temperature: temperature, ventKmh: vent, rafalesKmh: rafales,
                               phenomene: heuresDuPhenomene.contains(h) ? phenomene : nil)
        }
    }

    private func alerte(_ heures: [WeatherAdvice.Hour], creneau: WeatherAdvice.Slot = .evening) -> AlerteMeteo.Alerte? {
        AlerteMeteo.alerte(pour: demain, hours: heures, creneau: creneau, calendrier: cal)
    }

    // MARK: - Ce qu'elle dit

    func testBeauTempsRienADire() {
        XCTAssertNil(alerte(journee(demain)))
    }

    /// LE CAS QUI SE TAISAIT : de la pluie toute la journée. L'ancien conseil n'avait aucun créneau
    /// sec à proposer et ne disait rien. L'alerte la dit.
    func testPluieToutLeJourSAnnonceQuandMeme() {
        let resultat = alerte(journee(demain, pluie: Array(6...21)))
        XCTAssertEqual(resultat?.nature, .pluie)
        XCTAssertNil(resultat?.plusSec, "aucun créneau sec à proposer")
        XCTAssertEqual(resultat?.valeur, 90)
    }

    func testPluieDuSoirProposeLeMidi() {
        let resultat = alerte(journee(demain, pluie: Array(16...21)))
        XCTAssertEqual(resultat?.nature, .pluie)
        XCTAssertEqual(resultat?.plusSec, .morning, "le plus sec, et à égalité le plus tôt")
    }

    func testLOrageEstLePlusGrave() {
        let resultat = alerte(journee(demain, pluie: Array(17...20), vent: 50,
                                      phenomene: .orage, heuresDuPhenomene: [18]))
        XCTAssertEqual(resultat?.nature, .orage)
    }

    func testNeigeOuVerglas() {
        XCTAssertEqual(alerte(journee(demain, pluie: [18], chancePluie: 0.5, temperature: 1,
                                      phenomene: .neige, heuresDuPhenomene: [18]))?.nature, .neige)
        // Une pluie probable par moins de zéro : du verglas, même sans le mot « neige ».
        let verglas = alerte(journee(demain, pluie: [18], chancePluie: 0.6, temperature: -1))
        XCTAssertEqual(verglas?.nature, .neige)
        XCTAssertEqual(verglas?.valeur, -1)
    }

    func testVentFortOuRafales() {
        XCTAssertEqual(alerte(journee(demain, vent: 38))?.nature, .vent)
        XCTAssertEqual(alerte(journee(demain, vent: 20, rafales: 65))?.valeur, 65)
        XCTAssertNil(alerte(journee(demain, vent: 30, rafales: 50)))
    }

    func testChaleurEtGrandFroid() {
        XCTAssertEqual(alerte(journee(demain, temperature: 29))?.nature, .chaleur)
        XCTAssertEqual(alerte(journee(demain, temperature: -4))?.nature, .froid)
        XCTAssertNil(alerte(journee(demain, temperature: 26)))
        XCTAssertNil(alerte(journee(demain, temperature: -2)), "un matin d'hiver ordinaire ne vaut pas une alerte")
    }

    /// Seul le créneau de la séance compte : une averse à midi ne concerne pas la coureuse du soir.
    func testHorsDuCreneauRienNeCompte() {
        XCTAssertNil(alerte(journee(demain, pluie: [12, 13])))
        XCTAssertEqual(alerte(journee(demain, pluie: [12, 13]), creneau: .noon)?.nature, .pluie)
    }

    func testSansPrevisionRienNeSInvente() {
        XCTAssertNil(alerte([]))
        // Une prévision sans température ni vent ne fait ni chaleur, ni froid, ni vent.
        let nues = (17...20).map {
            WeatherAdvice.Hour(date: a($0, le: demain), precipitationChance: 0, precipitationIntensity: 0)
        }
        XCTAssertNil(alerte(nues))
    }

    // MARK: - Quand elle part

    func testElleArriveLaVeilleA19h() {
        XCTAssertEqual(AlerteMeteo.depart(pour: demain, creneau: .evening, maintenant: a(9), calendrier: cal), a(19))
    }

    func testApres19hElleArriveToutDeSuite() {
        XCTAssertEqual(AlerteMeteo.depart(pour: demain, creneau: .evening, maintenant: a(20), calendrier: cal),
                       a(20).addingTimeInterval(AlerteMeteo.toutDeSuite))
        // Le jour même, pour le soir, tant qu'il reste plus d'une heure.
        XCTAssertEqual(AlerteMeteo.depart(pour: demain, creneau: .evening, maintenant: a(14, le: demain), calendrier: cal),
                       a(14, le: demain).addingTimeInterval(AlerteMeteo.toutDeSuite))
        XCTAssertNil(AlerteMeteo.depart(pour: demain, creneau: .evening, maintenant: a(16, minute: 30, le: demain),
                                        calendrier: cal), "moins d'une heure avant la séance")
    }

    func testLaNuitElleAttend7h() {
        XCTAssertEqual(AlerteMeteo.depart(pour: demain, creneau: .evening, maintenant: a(23), calendrier: cal),
                       a(7, le: demain))
        XCTAssertEqual(AlerteMeteo.depart(pour: demain, creneau: .evening, maintenant: a(3, le: demain), calendrier: cal),
                       a(7, le: demain))
        // La séance du matin commence à 7 h : à 23 h la veille, il est déjà trop tard pour 7 h.
        XCTAssertNil(AlerteMeteo.depart(pour: demain, creneau: .morning, maintenant: a(23), calendrier: cal))
    }

    // MARK: - Ne jamais la répéter

    private func pluie(_ plusSec: WeatherAdvice.Slot? = nil) -> AlerteMeteo.Alerte {
        AlerteMeteo.Alerte(nature: .pluie, jour: demain, creneau: .evening, plusSec: plusSec, valeur: 80)
    }

    private func geste(_ alerte: AlerteMeteo.Alerte?, _ entree: AlerteMeteo.Entree?, a maintenant: Date) -> AlerteMeteo.Geste {
        AlerteMeteo.geste(alerte: alerte, jour: demain, creneau: .evening, entree: entree,
                          maintenant: maintenant, calendrier: cal)
    }

    func testUneAlerteNeuveSeProgramme() {
        XCTAssertEqual(geste(pluie(), nil, a: a(9)), .programmer(pluie(), a(19)))
    }

    func testUneAlerteProgrammeeSeReprogrammeSiElleChange() {
        let programmee = AlerteMeteo.Entree(nature: .pluie, depart: a(19))
        let vent = AlerteMeteo.Alerte(nature: .vent, jour: demain, creneau: .evening, plusSec: nil, valeur: 40)
        XCTAssertEqual(geste(vent, programmee, a: a(15)), .programmer(vent, a(19)), "pas encore partie : on la remplace")
        XCTAssertEqual(geste(nil, programmee, a: a(15)), .retirer, "il fera beau : elle ne part pas")
    }

    func testUneAlertePartieNeSeRepetePas() {
        let partie = AlerteMeteo.Entree(nature: .pluie, depart: a(19))
        XCTAssertEqual(geste(pluie(.noon), partie, a: a(21)), .rien)
        XCTAssertEqual(geste(pluie(), partie, a: a(8, le: demain)), .rien)
    }

    func testUneAlertePartieSeCorrigeSiLeTempsChange() {
        let partie = AlerteMeteo.Entree(nature: .pluie, depart: a(19))
        let orage = AlerteMeteo.Alerte(nature: .orage, jour: demain, creneau: .evening, plusSec: nil, valeur: nil)
        XCTAssertEqual(geste(orage, partie, a: a(8, le: demain)), .changer(orage))
        XCTAssertEqual(geste(nil, partie, a: a(8, le: demain)), .lever)
        XCTAssertEqual(geste(nil, partie, a: a(18, le: demain)), .rien, "la séance a commencé")
    }

    func testUneLeveeNeSeRepetePas() {
        let levee = AlerteMeteo.Entree(nature: nil, depart: a(8, le: demain))
        XCTAssertEqual(geste(nil, levee, a: a(10, le: demain)), .rien)
    }
}
