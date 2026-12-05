import XCTest
import SwiftData
@testable import Haizo

/// LE CHANTIER 2 DU CHECK-UP (5 décembre 2026) : ce que le plan ne doit plus jamais prescrire.
///
/// Chaque cas correspond à un défaut mesuré dans l'audit des plans (port ligne à ligne du moteur) :
/// une falaise de +52 % à +250 % de la sortie longue au passage base → spécifique, une sortie
/// longue à +83 % du déclaré dès le premier week-end d'un plan sans date, une semaine « allégée »
/// plus longue que la semaine de charge, et le fractionné collé au tempo chaque semaine du bloc
/// spécifique. `AdaptivePlanEngineSafetyTests` ne les voyait pas : sa fixture ne renseignait
/// jamais la plus longue sortie déclarée, et son seul test d'adjacence tournait sur HYROX.
///
/// Les tests portent sur les séances RÉELLEMENT générées, pas sur les fonctions d'aide.
final class SecuriteDuPlanTests: XCTestCase {

    private var container: ModelContainer!

    override func setUpWithError() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: UserProfile.self, configurations: config)
    }

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    /// Le profil que l'inscription actuelle produit : elle pose TOUJOURS une plus longue sortie,
    /// déduite du niveau. `weeksUntilRace: nil` donne un plan sans date.
    @MainActor
    private func profil(objectif: GoalType = .race,
                        distance: RaceDistance? = nil,
                        semainesAvantLaCourse: Int? = nil,
                        niveau: ExperienceLevel = .intermediaire,
                        plusLongueSortie: PlusLongueSortie,
                        jours: [Int] = [1, 2, 4, 6]) -> UserProfile {
        let p = UserProfile(name: "Test")
        p.goalId = objectif
        p.level = niveau
        p.raceDistance = distance
        p.plusLongueSortie = plusLongueSortie.rawValue
        p.runningDays = jours
        p.preferredLongRunDay = jours.max()
        let depart = Date()
        p.programStartDate = depart
        p.raceDate = semainesAvantLaCourse.flatMap {
            Calendar.current.date(byAdding: .weekOfYear, value: $0, to: depart)
        }
        container.mainContext.insert(p)
        return p
    }

    private func forme(_ p: UserProfile) -> AdaptivePlanEngine.ProgramShape {
        AdaptivePlanEngine.ProgramShape.compute(goal: p.goalId, raceDate: p.raceDate,
                                                from: p.programStartDate ?? .now)
    }

    /// La distance de la sortie longue d'une semaine, retrouvée depuis sa durée et l'allure de
    /// footing : le moteur parle en minutes, les règles de sécurité en kilomètres.
    @MainActor
    private func sortieLongueKm(semaine: Int, _ p: UserProfile) -> Double? {
        let jours = AdaptivePlanEngine.generateWeekSessions(weekNumber: semaine, tier: p.weekTier, profile: p)
        guard let s = jours.first(where: { $0.weekday == p.preferredLongRunDay })?.session else { return nil }
        let allure = PaceModel.zones(for: p).easySecPerKm
        guard allure > 0 else { return nil }
        return Double(s.durationMinutes) * 60 / allure
    }

    /// Les vingt minutes au minimum d'une sortie longue, en kilomètres, à son allure de footing.
    private func plancherKm(_ p: UserProfile) -> Double {
        20 * 60 / PaceModel.zones(for: p).easySecPerKm
    }

    /// Les semaines de charge d'un intervalle : les décharges sont un retour en arrière voulu, pas
    /// un pas de progression.
    private func semainesDeCharge(_ s: AdaptivePlanEngine.ProgramShape, jusqua derniere: Int) -> [Int] {
        (1...derniere).filter { AdaptivePlanEngine.trainingBlock(forWeek: $0, shape: s) != .deload }
    }

    // MARK: - La falaise base → spécifique

    /// Les cas que l'audit a chiffrés, et leurs voisins : quatre distances, trois points de départ,
    /// trois niveaux. Aucun pas de plus de 15 % entre deux semaines de charge, base et spécifique
    /// compris, ce qui est exactement ce que le raccord des deux blocs devait garantir.
    @MainActor
    func testLaSortieLongueNeSauteJamaisAuPassageDeLaBaseAuSpecifique() {
        // Les plans courts compris : à quatre semaines, le spécifique ne compte qu'une semaine de
        // charge, et la rampe rendait sa cible d'un coup (+829 % pour un marathon).
        let cas: [(RaceDistance, Int)] = [(.marathon, 15), (.semi, 11), (.marathon, 8), (.k10, 9), (.marathon, 20),
                                          (.marathon, 4), (.semi, 5), (.k10, 6)]
        for (distance, semaines) in cas {
            for depart in [PlusLongueSortie.de3a5, .de5a10, .de10a15] {
                for niveau in ExperienceLevel.allCases {
                    let p = profil(distance: distance, semainesAvantLaCourse: semaines,
                                   niveau: niveau, plusLongueSortie: depart)
                    let s = forme(p)
                    // Jusqu'à la course : l'affûtage aussi doit rester dans la règle.
                    guard let fin = s.totalWeeks, fin >= 2 else { continue }
                    let km = semainesDeCharge(s, jusqua: fin).compactMap { sortieLongueKm(semaine: $0, p) }
                    for (avant, apres) in zip(km, km.dropFirst()) where avant > 0 {
                        let hausse = (apres - avant) / avant
                        XCTAssertLessThanOrEqual(
                            hausse, 0.15,
                            "\(distance) à \(semaines) sem., départ \(depart), \(niveau) : +\(Int(hausse * 100)) % d'une semaine de charge à la suivante")
                    }
                }
            }
        }
    }

    /// La première sortie longue d'un plan daté part de ce qu'elle a déclaré, pas de la course.
    @MainActor
    func testLaPremiereSortieLonguePartDeCeQuElleADeclare() {
        for depart in [PlusLongueSortie.de3a5, .de5a10] {
            let p = profil(distance: .marathon, semainesAvantLaCourse: 16,
                           niveau: .debutante, plusLongueSortie: depart)
            guard let premiere = sortieLongueKm(semaine: 1, p) else { return XCTFail("pas de sortie longue en S1") }
            XCTAssertLessThanOrEqual(premiere, max(depart.km * 1.1, plancherKm(p)) + 0.1,
                                     "départ \(depart) : \(premiere) km dès la première semaine")
        }
    }

    /// L'affûtage allège ce qu'elle a porté. Sa « sortie courte » valait 14,8 km pour tout marathon,
    /// trois fois la plus longue sortie d'une débutante à huit semaines.
    @MainActor
    func testLAffutageNeDepassePasLePicDeLaPreparation() {
        for (distance, semaines) in [(RaceDistance.marathon, 8), (.marathon, 15), (.semi, 11), (.k10, 9)] {
            for niveau in ExperienceLevel.allCases {
                let p = profil(distance: distance, semainesAvantLaCourse: semaines,
                               niveau: niveau, plusLongueSortie: .de3a5)
                let s = forme(p)
                guard let total = s.totalWeeks, s.baseWeeks + s.specificWeeks >= 1 else { continue }
                let pic = (1...(s.baseWeeks + s.specificWeeks)).compactMap { sortieLongueKm(semaine: $0, p) }.max() ?? 0
                for semaine in 1...total where AdaptivePlanEngine.trainingBlock(forWeek: semaine, shape: s) == .affutage {
                    guard let km = sortieLongueKm(semaine: semaine, p) else { continue }
                    XCTAssertLessThanOrEqual(km, max(pic, plancherKm(p)) + 0.1,
                                             "\(distance) à \(semaines) sem., \(niveau), S\(semaine) : affûtage à \(km) km pour un pic à \(pic) km")
                }
            }
        }
    }

    // MARK: - Les plans sans date

    /// « Préparer une course », tant que la course n'est pas choisie, et tous les objectifs sans
    /// date : la sortie longue monte depuis la plus longue sortie déclarée, sans pas de plus de 15 %,
    /// au lieu de tomber sur la cible dès le premier week-end.
    @MainActor
    func testUnPlanSansDateMonteDepuisLaPlusLongueSortieDeclaree() {
        for objectif in [GoalType.progress, .restart] {
            let p = profil(objectif: objectif, niveau: .debutante, plusLongueSortie: .de3a5)
            let s = forme(p)
            XCTAssertNil(s.totalWeeks, "\(objectif) doit être un plan sans date")

            guard let premiere = sortieLongueKm(semaine: 1, p) else { return XCTFail("pas de sortie longue en S1") }
            XCTAssertLessThanOrEqual(premiere, max(3 * 1.1, plancherKm(p)) + 0.1,
                                     "\(objectif) : \(premiere) km dès le premier week-end pour qui court 3 km")

            let km = semainesDeCharge(s, jusqua: 16).compactMap { sortieLongueKm(semaine: $0, p) }
            for (avant, apres) in zip(km, km.dropFirst()) where avant > 0 {
                XCTAssertLessThanOrEqual((apres - avant) / avant, 0.15, "\(objectif) : la sortie longue bondit")
            }
            // Et elle finit bien par monter : une rampe qui resterait plate serait un autre défaut.
            XCTAssertGreaterThan(km.last ?? 0, premiere, "\(objectif) : la sortie longue ne progresse jamais")
        }
    }

    // MARK: - La semaine allégée

    /// Une semaine « allégée » ne propose jamais plus que la semaine de charge qui la précède. Le
    /// plancher de cinq kilomètres le faisait chez une débutante (3,6 km, puis 5,1 km « allégée »).
    @MainActor
    func testUneDechargeNeDepassePasLaSemaineQuiLaPrecede() {
        let profils = [
            profil(distance: .k10, semainesAvantLaCourse: 12, niveau: .debutante, plusLongueSortie: .de3a5),
            profil(distance: .marathon, semainesAvantLaCourse: 16, niveau: .debutante, plusLongueSortie: .de3a5),
            profil(objectif: .progress, niveau: .debutante, plusLongueSortie: .de3a5),
        ]
        for p in profils {
            let s = forme(p)
            let fin = s.totalWeeks.map { s.baseWeeks + s.specificWeeks } ?? 16
            for semaine in 2...max(2, fin) where AdaptivePlanEngine.trainingBlock(forWeek: semaine, shape: s) == .deload {
                guard let allegee = sortieLongueKm(semaine: semaine, p),
                      let avant = sortieLongueKm(semaine: semaine - 1, p) else { continue }
                XCTAssertLessThanOrEqual(allegee, avant + 0.1,
                                         "\(p.goalId) S\(semaine) : la sortie « allégée » (\(allegee) km) dépasse la semaine de charge (\(avant) km)")
            }
        }
    }

    // MARK: - Jamais deux séances dures de suite

    /// Toutes les semaines d'un plan, pour les jeux de jours que pose l'inscription (deux à cinq) et
    /// pour six jours. Deux séances de qualité chaussées ne tombent jamais sur deux jours de suite.
    @MainActor
    func testJamaisDeuxSeancesDuresDeuxJoursDeSuite() {
        let jeux: [[Int]] = [[2, 6], [1, 3, 6], [1, 2, 4, 6], [0, 1, 3, 4, 6], [0, 1, 2, 4, 5, 6]]
        for jours in jeux {
            for (distance, semaines) in [(RaceDistance.marathon, 16), (.semi, 12), (.k10, 9)] {
                let p = profil(distance: distance, semainesAvantLaCourse: semaines,
                               plusLongueSortie: .de5a10, jours: jours)
                guard let total = forme(p).totalWeeks else { return XCTFail("plan daté attendu") }
                for semaine in 1...total {
                    let semaineGeneree = AdaptivePlanEngine.generateWeekSessions(weekNumber: semaine, tier: 1, profile: p)
                    let dures = Set(semaineGeneree.compactMap { jour -> Int? in
                        guard let s = jour.session, s.role == .speed,
                              s.kind?.disciplines.contains(where: { $0.wearsShoes }) ?? true else { return nil }
                        return jour.weekday
                    })
                    for jour in dures {
                        XCTAssertFalse(dures.contains(jour + 1),
                                       "\(jours.count) jours, \(distance), S\(semaine) : séances dures le jour \(jour) et le jour \(jour + 1)")
                    }
                }
            }
        }
    }

    /// Le déplacement ne retire rien : la semaine garde ses deux séances de qualité quand elle a la
    /// place de les écarter. C'est le cas du jeu à quatre jours que pose l'inscription.
    @MainActor
    func testLEcartNeRetirePasLaQualiteQuandLaSemaineAPlace() {
        let p = profil(distance: .marathon, semainesAvantLaCourse: 16, plusLongueSortie: .de5a10, jours: [1, 2, 4, 6])
        let s = forme(p)
        let semaine = s.baseWeeks + 1 == 4 ? s.baseWeeks + 2 : s.baseWeeks + 1
        XCTAssertEqual(AdaptivePlanEngine.trainingBlock(forWeek: semaine, shape: s), .specifique)
        let dures = AdaptivePlanEngine.generateWeekSessions(weekNumber: semaine, tier: 1, profile: p)
            .filter { $0.session?.role == .speed }
        XCTAssertEqual(dures.count, 2, "le bloc spécifique garde son fractionné et son tempo")
    }
}
