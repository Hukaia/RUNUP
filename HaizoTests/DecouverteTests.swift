import XCTest
@testable import Haizo

/// LE PLAN D'ABORD, L'OFFRE ENSUITE (chantier 3 du check-up) : la fenêtre de trois jours et ce
/// qu'elle ouvre. Une base de préférences à part, vidée à chaque cas : ces tests ne doivent jamais
/// toucher les vraies préférences de l'app.
final class DecouverteTests: XCTestCase {

    private var defaults: UserDefaults!
    private let suite = "DecouverteTests"
    private let inscription = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        defaults = nil
        super.tearDown()
    }

    private func heures(_ h: Double) -> Date { inscription.addingTimeInterval(h * 3600) }

    /// Une personne inscrite avant cette version n'a pas de date de début : rien ne change pour elle.
    func testSansDebutRienNEstOuvertNiTermine() {
        XCTAssertFalse(Decouverte.enCours(maintenant: heures(1), defaults: defaults))
        XCTAssertFalse(Decouverte.estTerminee(maintenant: heures(100), defaults: defaults))
    }

    func testTroisJoursPileApresLInscription() {
        Decouverte.commencer(maintenant: inscription, defaults: defaults)
        XCTAssertTrue(Decouverte.enCours(maintenant: inscription, defaults: defaults))
        XCTAssertTrue(Decouverte.enCours(maintenant: heures(71.9), defaults: defaults))
        XCTAssertFalse(Decouverte.enCours(maintenant: heures(72), defaults: defaults))
        XCTAssertFalse(Decouverte.estTerminee(maintenant: heures(71.9), defaults: defaults))
        XCTAssertTrue(Decouverte.estTerminee(maintenant: heures(72), defaults: defaults))
    }

    /// Refaire l'inscription ne rouvre pas trois jours.
    func testLeDebutNeSePoseQuUneFois() {
        Decouverte.commencer(maintenant: inscription, defaults: defaults)
        Decouverte.commencer(maintenant: heures(200), defaults: defaults)
        XCTAssertEqual(Decouverte.debut(defaults: defaults), inscription)
        XCTAssertFalse(Decouverte.enCours(maintenant: heures(201), defaults: defaults))
    }

    /// Une horloge reculée avant l'inscription n'ouvre rien.
    func testUneHorlogeReculeeNOuvrePas() {
        Decouverte.commencer(maintenant: inscription, defaults: defaults)
        XCTAssertFalse(Decouverte.enCours(maintenant: heures(-1), defaults: defaults))
    }

    /// Le plan et la préparation d'une course s'ouvrent ; le coach, le coach vocal, les prédictions
    /// et la charge d'entraînement restent réservés.
    func testLaDecouverteOuvreLePlanPasLeCoach() {
        for feature in PlusFeature.allCases {
            let ouvert = Entitlement.unlocks(feature, isSubscribed: false, canSell: true, enDecouverte: true)
            XCTAssertEqual(ouvert, feature == .adaptivePlan || feature == .raceGoal, "\(feature)")
            XCTAssertFalse(Entitlement.unlocks(feature, isSubscribed: false, canSell: true, enDecouverte: false),
                           "hors découverte, \(feature) reste réservé")
        }
    }

    /// L'offre déjà montrée l'est pour de bon : la même clé que l'offre de fin d'inscription d'avant.
    func testLOffreDejaProposeeLitLaClePartagee() {
        XCTAssertFalse(Decouverte.offreDejaProposee(defaults: defaults))
        defaults.set(true, forKey: Decouverte.cleDeLOffreProposee)
        XCTAssertTrue(Decouverte.offreDejaProposee(defaults: defaults))
        XCTAssertEqual(Decouverte.cleDeLOffreProposee, "paywall.introShown.v1")
    }
}
