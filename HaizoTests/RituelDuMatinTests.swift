import XCTest
import SwiftData
@testable import Haizo

/// Ce que le rituel du matin promet, et ce qu'il ne doit jamais faire. Voir `RituelDuMatin`.
///
/// Les deux promesses qui comptent : « Coup de mou » allège vraiment, et survit à une
/// régénération de la semaine ; « Pleine forme » ne rallonge jamais rien.
final class RituelDuMatinTests: XCTestCase {

    private var container: ModelContainer!

    override func setUpWithError() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: UserProfile.self, configurations: config)
    }

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    /// Sept jours de course : « aujourd'hui » porte une séance quel que soit le jour où la CI tourne.
    @MainActor
    private func profil() -> UserProfile {
        let p = UserProfile(name: "Test")
        p.goalId = .race
        p.raceDistance = .semi
        p.level = .intermediaire
        p.runningDays = [0, 1, 2, 3, 4, 5, 6]
        p.preferredLongRunDay = 6
        p.programStartDate = Date()
        p.raceDate = Calendar.current.date(byAdding: .weekOfYear, value: 12, to: Date())
        container.mainContext.insert(p)
        AdaptivePlanEngine.applyProgramSettingsChange(p)
        return p
    }

    private func duree(_ p: UserProfile) -> Int {
        p.weekSessions.first { $0.weekday == AdaptivePlanEngine.currentWeekdayIndex() }?.session?.durationMinutes ?? 0
    }

    // MARK: - Coup de mou

    @MainActor
    func testUnCoupDeMouAllegeLaSeanceDuJour() {
        let p = profil()
        let avant = p.todaySession
        XCTAssertGreaterThan(avant.durationMinutes, 0)

        let effet = AdaptivePlanEngine.repondreAuMatin(.coupDeMou, profile: p)

        XCTAssertEqual(effet, avant.isIntervalSession || avant.zone.contains("3") || avant.zone.contains("4")
                       ? .allegeeQualite : .allegeeSouple)
        XCTAssertLessThan(duree(p), avant.durationMinutes, "la séance doit raccourcir")
        XCTAssertLessThan(p.todaySession.durationMinutes, avant.durationMinutes, "l'accueil lit todaySession")
        XCTAssertEqual(p.todaySession.adjustment, RituelDuMatin.raisonDuCoupDeMou)
        XCTAssertEqual(p.reponseDuMatin?.forme, .coupDeMou)
        XCTAssertEqual(p.reponseDuMatin?.effet, effet)
    }

    /// L'allègement est une ENTRÉE du générateur : une régénération (un réglage changé, le coach)
    /// le relit au lieu de l'effacer.
    @MainActor
    func testLeCoupDeMouSurvitAUneRegeneration() {
        let p = profil()
        AdaptivePlanEngine.repondreAuMatin(.coupDeMou, profile: p)
        let allegee = duree(p)
        AdaptivePlanEngine.applyProgramSettingsChange(p)
        XCTAssertEqual(duree(p), allegee)
    }

    /// Le reste de la semaine ne bouge pas.
    @MainActor
    func testLeCoupDeMouNeToucheQuAujourdhui() {
        let p = profil()
        let aujourdhui = AdaptivePlanEngine.currentWeekdayIndex()
        let autres = p.weekSessions.filter { $0.weekday != aujourdhui }.map(\.session)
        AdaptivePlanEngine.repondreAuMatin(.coupDeMou, profile: p)
        XCTAssertEqual(p.weekSessions.filter { $0.weekday != aujourdhui }.map(\.session), autres)
    }

    /// Redonner la même réponse ne raccourcit pas deux fois, et le coach redit la même chose.
    @MainActor
    func testDeuxCoupsDeMouNeRaccourcissentPasDeuxFois() {
        let p = profil()
        let premier = AdaptivePlanEngine.repondreAuMatin(.coupDeMou, profile: p)
        let allegee = duree(p)
        let second = AdaptivePlanEngine.repondreAuMatin(.coupDeMou, profile: p)
        XCTAssertEqual(second, premier)
        XCTAssertEqual(duree(p), allegee)
    }

    /// Déjà allégée par une nuit courte : la réponse n'ajoute rien, et l'allègement reste.
    @MainActor
    func testApresUneNuitCourteLeCoupDeMouNAjouteRien() {
        let p = profil()
        XCTAssertTrue(AdaptivePlanEngine.applySameDayAdjustmentIfNeeded(p, sommeil: .lu(4.5)))
        let apresLaNuit = duree(p)
        XCTAssertEqual(AdaptivePlanEngine.repondreAuMatin(.coupDeMou, profile: p), .dejaAllegee)
        XCTAssertEqual(duree(p), apresLaNuit)
        XCTAssertEqual(p.allegementDuJour?.raison, "Allégée · nuit courte")
    }

    // MARK: - Changer d'avis

    @MainActor
    func testChangerDAvisRendLaSeancePrevue() {
        let p = profil()
        let prevue = duree(p)
        AdaptivePlanEngine.repondreAuMatin(.coupDeMou, profile: p)
        XCTAssertEqual(AdaptivePlanEngine.repondreAuMatin(.caVa, profile: p), .retablie)
        XCTAssertEqual(duree(p), prevue)
        XCTAssertNil(p.allegementDuJour)
    }

    /// « Ça va » ne retire QUE l'allègement qui vient de la réponse : celui d'une nuit courte reste.
    @MainActor
    func testCaVaNeRetirePasLAllegementDUneNuitCourte() {
        let p = profil()
        XCTAssertTrue(AdaptivePlanEngine.applySameDayAdjustmentIfNeeded(p, sommeil: .lu(4.5)))
        let apresLaNuit = duree(p)
        XCTAssertEqual(AdaptivePlanEngine.repondreAuMatin(.caVa, profile: p), .inchangee)
        XCTAssertEqual(duree(p), apresLaNuit)
        XCTAssertNotNil(p.allegementDuJour)
    }

    // MARK: - Pleine forme

    /// Une bonne matinée n'est pas une raison d'en faire plus que ce que le plan prévoit.
    @MainActor
    func testPleineFormeNeRallongeJamais() {
        let p = profil()
        let prevue = p.todaySession
        XCTAssertEqual(AdaptivePlanEngine.repondreAuMatin(.pleineForme, profile: p), .inchangee)
        XCTAssertEqual(p.todaySession, prevue)
    }

    // MARK: - Quand la question se pose

    func testLaQuestionSePoseUneFoisParJour() {
        let maintenant = Date()
        let hier = Calendar.current.date(byAdding: .day, value: -1, to: maintenant)!
        func demande(_ reponse: ReponseDuMatin?, phase: ProgramPhase = .active,
                     seance: Bool = true, faite: Bool = false) -> Bool {
            RituelDuMatin.doitDemander(phase: phase, aUneSeance: seance, faite: faite,
                                       reponse: reponse, maintenant: maintenant)
        }
        XCTAssertTrue(demande(nil))
        XCTAssertFalse(demande(ReponseDuMatin(le: maintenant, forme: .caVa, effet: .inchangee)))
        XCTAssertTrue(demande(ReponseDuMatin(le: hier, forme: .coupDeMou, effet: .allegeeSouple)),
                      "la réponse d'hier ne vaut pas pour aujourd'hui")
        XCTAssertTrue(demande(nil, phase: .freerun))
        XCTAssertFalse(demande(nil, seance: false), "pas un jour de repos")
        XCTAssertFalse(demande(nil, faite: true), "pas une fois la séance faite")
        XCTAssertFalse(demande(nil, phase: .recovery))
        XCTAssertFalse(demande(nil, phase: .choice))
    }

    /// SEULEMENT LES JOURS OÙ ELLE SERT (19 décembre 2026) : un fractionné, une séance au seuil ou
    /// plus vite, une sortie longue. Pas un footing tranquille, et pas une séance déjà allégée ce
    /// matin par une nuit courte : il n'y aurait plus rien à adapter.
    func testLaQuestionNeSePoseQuUnJourDeSeanceCle() {
        let maintenant = Date()
        func seance(_ kind: SessionKind?, zone: String) -> WorkoutSession {
            WorkoutSession(title: "Séance", subtitle: "", durationMinutes: 50, pace: "5:30", zone: zone, kind: kind)
        }
        let footing = seance(.easyFooting, zone: "Z2")
        let sortieLongue = seance(.longRun, zone: "Z2")
        let seuil = seance(.tempoRun, zone: "Z3")
        let fractionne = seance(.vo2maxIntervals, zone: "Z5")

        XCTAssertFalse(RituelDuMatin.estUneSeanceCle(footing))
        XCTAssertTrue(RituelDuMatin.estUneSeanceCle(sortieLongue))
        XCTAssertTrue(RituelDuMatin.estUneSeanceCle(seuil))
        XCTAssertTrue(RituelDuMatin.estUneSeanceCle(fractionne))

        XCTAssertFalse(RituelDuMatin.vautLaPeine(seance: footing, allegementDuJour: nil, maintenant: maintenant))
        XCTAssertTrue(RituelDuMatin.vautLaPeine(seance: fractionne, allegementDuJour: nil, maintenant: maintenant))
        let nuitCourte = AllegementDuJour(le: maintenant, raison: "Allégée · nuit courte")
        XCTAssertFalse(RituelDuMatin.vautLaPeine(seance: fractionne, allegementDuJour: nuitCourte, maintenant: maintenant),
                       "déjà allégée ce matin : rien à demander")
        let hier = Calendar.current.date(byAdding: .day, value: -1, to: maintenant)!
        XCTAssertTrue(RituelDuMatin.vautLaPeine(seance: fractionne,
                                                allegementDuJour: AllegementDuJour(le: hier, raison: "Allégée · nuit courte"),
                                                maintenant: maintenant),
                      "l'allègement d'hier ne compte pas aujourd'hui")
        let parLaReponse = AllegementDuJour(le: maintenant, raison: RituelDuMatin.raisonDuCoupDeMou)
        XCTAssertTrue(RituelDuMatin.vautLaPeine(seance: fractionne, allegementDuJour: parLaReponse, maintenant: maintenant),
                      "l'allègement qui vient de la réponse ne retire pas la question : doitDemander s'en charge")
    }

    // MARK: - La réponse enregistrée

    /// SwiftData arrête le processus sur un `decode` dont la clé manque : tout est `decodeIfPresent`.
    func testUneReponseIllisibleSeDecodeSansPlanter() throws {
        let vide = try JSONDecoder().decode(ReponseDuMatin.self, from: Data("{}".utf8))
        XCTAssertEqual(vide.forme, .caVa)
        XCTAssertEqual(vide.effet, .inchangee)
        XCTAssertFalse(vide.donnee(le: Date()), "une réponse sans jour n'est la réponse d'aucun jour")

        let inconnue = try JSONDecoder().decode(
            ReponseDuMatin.self, from: Data(#"{"forme":"autre","effet":"autre"}"#.utf8))
        XCTAssertEqual(inconnue.forme, .caVa)
        XCTAssertEqual(inconnue.effet, .inchangee)
    }

    // MARK: - La réponse donnée depuis la notification

    func testChaqueActionRendSaForme() {
        for forme in FormeDuMatin.allCases {
            XCTAssertEqual(RituelDuMatin.forme(dAction: RituelDuMatin.identifiantDAction(forme)), forme)
        }
        XCTAssertNil(RituelDuMatin.forme(dAction: "com.apple.UNNotificationDefaultActionIdentifier"),
                     "toucher la notification n'est pas répondre")
    }

    /// Le relais rend la réponse une fois, le jour même ; celle d'hier ne vaut rien.
    func testLeRelaisRendLaReponseUneFoisLeJourMeme() throws {
        let suite = "RituelDuMatinTests.relais"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let maintenant = Date()

        RituelDuMatin.mettreEnAttente(.coupDeMou, maintenant: maintenant, defaults: defaults)
        XCTAssertEqual(RituelDuMatin.prendreEnAttente(maintenant: maintenant, defaults: defaults), .coupDeMou)
        XCTAssertNil(RituelDuMatin.prendreEnAttente(maintenant: maintenant, defaults: defaults),
                     "lue une fois, pas deux")

        let hier = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: maintenant))
        RituelDuMatin.mettreEnAttente(.coupDeMou, maintenant: hier, defaults: defaults)
        XCTAssertNil(RituelDuMatin.prendreEnAttente(maintenant: maintenant, defaults: defaults))
        XCTAssertNil(defaults.dictionary(forKey: RituelDuMatin.cleEnAttente), "et elle est retirée")
    }

    func testLesValeursDeLaMesureSontFermees() {
        XCTAssertEqual(FormeDuMatin.allCases.map(\.mesure), ["pleine_forme", "ca_va", "coup_de_mou"])
    }
}
