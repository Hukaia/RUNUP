import XCTest
import SwiftData
@testable import Haizo

/// Les séances faites (chantiers Ladder, 20 décembre 2026) : la série des semaines tenues, les
/// médailles de bloc, les paliers. Voir `SeancesFaites`.
final class SeancesFaitesTests: XCTestCase {

    private let calendrier = AdaptivePlanEngine.mondayCalendar
    /// Lundi 2 novembre 2026, midi UTC : lundi dans tous les fuseaux du simulateur.
    private let debut = Date(timeIntervalSince1970: 1_793_620_800)

    private func lundi(_ semaine: Int) -> Date {
        calendrier.date(byAdding: .weekOfYear, value: semaine - 1,
                        to: calendrier.dateInterval(of: .weekOfYear, for: debut)?.start ?? debut) ?? debut
    }

    private func bilan(_ numero: Int, _ prevues: Int, _ faites: Int, bloc: AdaptivePlanEngine.TrainingBlock = .base,
                       total: Int? = 12, programme: Date? = nil) -> BilanDeSemaine {
        BilanDeSemaine(lundi: lundi(numero), numero: numero, bloc: bloc.rawValue, prevues: prevues, faites: faites,
                       debutDuProgramme: programme ?? debut, totalSemaines: total)
    }

    // MARK: - La série

    func testLaSerieCompteLesSemainesTenuesDAffilee() {
        let liste = [bilan(1, 4, 2), bilan(2, 4, 4), bilan(3, 3, 3), bilan(4, 4, 5)]
        XCTAssertEqual(SeancesFaites.semainesTenues(liste, lundiCourant: lundi(5), enCours: (4, 1)), 3)
    }

    func testLaSemaineEnCoursCompteDesQuElleEstTenueEtNeCasseRienAvant() {
        let liste = [bilan(1, 4, 4)]
        XCTAssertEqual(SeancesFaites.semainesTenues(liste, lundiCourant: lundi(2), enCours: (4, 4)), 2)
        XCTAssertEqual(SeancesFaites.semainesTenues(liste, lundiCourant: lundi(2), enCours: (4, 0)), 1,
                       "une semaine pas finie ne casse pas la série")
    }

    func testUneSemaineManquanteCasseLaSerie() {
        // La semaine 3 n'a pas de bilan : l'app n'a rien vu passer, on ne sait pas qu'elle a été tenue.
        let liste = [bilan(1, 4, 4), bilan(2, 4, 4), bilan(4, 4, 4)]
        XCTAssertEqual(SeancesFaites.semainesTenues(liste, lundiCourant: lundi(5), enCours: nil), 1)
    }

    func testUneSemaineRateeRemetAZero() {
        let liste = [bilan(1, 4, 4), bilan(2, 4, 3)]
        XCTAssertEqual(SeancesFaites.semainesTenues(liste, lundiCourant: lundi(3), enCours: (4, 0)), 0)
    }

    func testRejouerUneTransitionNeCompteRienDeuxFois() {
        var liste = SeancesFaites.enregistrer(bilan(1, 4, 3), dans: [])
        liste = SeancesFaites.enregistrer(bilan(1, 4, 4), dans: liste)
        XCTAssertEqual(liste.count, 1)
        XCTAssertEqual(liste.first?.faites, 4, "le dernier bilan d'une semaine remplace le précédent")
    }

    // MARK: - Les médailles

    func testUnBlocTermineDonneSaMedailleEtLaRecupNeLeCoupePas() throws {
        let liste = [bilan(1, 4, 4), bilan(2, 4, 3), bilan(3, 3, 3, bloc: .deload), bilan(4, 4, 4),
                     bilan(5, 5, 5, bloc: .specifique)]
        let medailles = SeancesFaites.medailles(liste, programmeEnCours: debut)
        XCTAssertEqual(medailles.count, 1, "le spécifique est en cours : pas encore de médaille")
        let base = try XCTUnwrap(medailles.first)
        XCTAssertEqual(base.genre, .base)
        XCTAssertEqual(base.semaines, 4, "la semaine allégée reste dans le bloc")
        XCTAssertEqual(base.prevues, 15)
        XCTAssertEqual(base.faites, 14)
        XCTAssertFalse(base.pleine)
    }

    func testLeProgrammeFiniFermeSonDernierBloc() {
        let liste = [bilan(1, 4, 4), bilan(2, 3, 3, bloc: .affutage)]
        XCTAssertEqual(SeancesFaites.medailles(liste, programmeEnCours: debut).map(\.genre), [.base])
        let fini = SeancesFaites.medailles(liste, programmeEnCours: nil)
        XCTAssertEqual(fini.map(\.genre), [.affutage, .base], "la plus récente d'abord")
        XCTAssertEqual(fini.first?.pleine, true)
    }

    func testDeuxProgrammesNePartagentPasLeursMedailles() {
        let autre = calendrier.date(byAdding: .weekOfYear, value: 10, to: debut) ?? debut
        let liste = [bilan(1, 4, 4), bilan(2, 3, 3, bloc: .affutage),
                     BilanDeSemaine(lundi: lundi(11), numero: 1, bloc: AdaptivePlanEngine.TrainingBlock.base.rawValue,
                                    prevues: 4, faites: 4, debutDuProgramme: autre, totalSemaines: 12)]
        // Le nouveau programme est en cours : sa base n'a pas de médaille, l'ancien programme a les siennes.
        XCTAssertEqual(SeancesFaites.medailles(liste, programmeEnCours: autre).count, 2)
    }

    func testUnProgrammeSansDateDonneUneMedailleParCycleDeQuatreSemaines() {
        let liste = (1...6).map { bilan($0, 3, 3, total: nil) }
        let medailles = SeancesFaites.medailles(liste, programmeEnCours: debut)
        XCTAssertEqual(medailles.map(\.genre), [.cycle(1)], "le deuxième cycle n'a que deux semaines")
        XCTAssertEqual(medailles.first?.semaines, SeancesFaites.semainesParCycle)
    }

    // MARK: - Les paliers et les célébrations

    func testLesPaliers() {
        XCTAssertNil(SeancesFaites.palier(pour: 9))
        XCTAssertEqual(SeancesFaites.palier(pour: 10), 10)
        XCTAssertEqual(SeancesFaites.palier(pour: 49), 25)
        XCTAssertEqual(SeancesFaites.prochainPalier(apres: 49), 50)
        XCTAssertNil(SeancesFaites.prochainPalier(apres: 500))
        XCTAssertEqual(SeancesFaites.total([bilan(1, 4, 4), bilan(2, 4, 3)], faitesCetteSemaine: 2), 9)
    }

    func testOnNeCelebreQueCeQuiVientDArriver() {
        func etat(_ total: Int, tenue: Bool, serie: Int) -> SeancesFaites.Etat {
            SeancesFaites.Etat(semainesTenues: serie, total: total, prochainPalier: nil, medailles: [],
                               semaineTenue: tenue, rienEncore: false)
        }
        XCTAssertEqual(SeancesFaites.celebrations(avant: etat(9, tenue: false, serie: 2), apres: etat(10, tenue: true, serie: 3)),
                       [.semaineTenue(serie: 3), .palier(10)])
        XCTAssertEqual(SeancesFaites.celebrations(avant: etat(10, tenue: true, serie: 3), apres: etat(11, tenue: true, serie: 3)), [],
                       "une séance de plus une semaine déjà tenue ne refête rien")
    }

    // MARK: - Le moteur garde le bilan de la semaine qui se termine

    @MainActor
    func testLeMoteurGardeLeBilanDeLaSemaineQuiSeTermineUneSeuleFois() throws {
        let conteneur = try ModelContainer(for: UserProfile.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let p = UserProfile(name: "Test")
        p.goalId = .race
        p.raceDistance = .semi
        p.runningDays = [1, 3, 5]
        p.preferredLongRunDay = 5
        p.programStartDate = debut
        p.raceDate = calendrier.date(byAdding: .weekOfYear, value: 12, to: debut)
        p.programPhase = .active
        p.weekNumber = 2
        conteneur.mainContext.insert(p)
        p.weekSessions = AdaptivePlanEngine.generateWeekSessions(weekNumber: 2, tier: p.weekTier, profile: p)
        let forme = AdaptivePlanEngine.ProgramShape.compute(goal: p.goalId, raceDate: p.raceDate, from: debut)
        let premierLundi = lundi(1)

        AdaptivePlanEngine.enregistrerLeBilanDeLaSemaine(p, premierLundi: premierLundi, shape: forme)
        AdaptivePlanEngine.enregistrerLeBilanDeLaSemaine(p, premierLundi: premierLundi, shape: forme)

        XCTAssertEqual(p.bilans.count, 1, "rejouée, la transition ne compte pas la semaine deux fois")
        let gardee = try XCTUnwrap(p.bilans.first)
        XCTAssertEqual(gardee.numero, 2)
        XCTAssertEqual(gardee.lundi, lundi(2))
        XCTAssertEqual(gardee.prevues, AdaptivePlanEngine.bilanDeLaSemaine(p).prevues)
        XCTAssertGreaterThan(gardee.prevues, 0, "TÉMOIN : un plan à trois jours prévoit des séances")
        XCTAssertEqual(gardee.totalSemaines, forme.totalWeeks)
    }

    func testUnBilanRelitSesClesManquantesSansTomber() throws {
        let relu = try JSONDecoder().decode(BilanDeSemaine.self, from: Data("{}".utf8))
        XCTAssertEqual(relu.prevues, 0)
        XCTAssertFalse(relu.tenue)
    }
}
