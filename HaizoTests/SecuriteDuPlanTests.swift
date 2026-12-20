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
    ///
    /// LE JOUR DE COURSE N'EST PAS UNE SORTIE LONGUE, et il faut l'écarter ici. Ces profils posent
    /// la course exactement N semaines après « maintenant », donc le même jour de la semaine que
    /// celui où le banc tourne. Un dimanche, elle tombe sur le jour de la sortie longue
    /// (`preferredLongRunDay`, le plus grand des `jours`), et la semaine de course porte ce jour-là
    /// la course elle-même (`SessionKind.raceDay`, 36 km pour un marathon). Lue comme une sortie
    /// longue, elle faisait « affûtage à 36 km pour un pic à 4,4 km » et « +577 % » : 75 échecs à
    /// la CI du dimanche 20 décembre 2026, sur un moteur qui n'avait pas bougé depuis la veille,
    /// où les mêmes tests passaient parce que la course tombait un samedi.
    @MainActor
    private func sortieLongueKm(semaine: Int, _ p: UserProfile) -> Double? {
        let jours = AdaptivePlanEngine.generateWeekSessions(weekNumber: semaine, tier: p.weekTier, profile: p)
        guard let s = jours.first(where: { $0.weekday == p.preferredLongRunDay })?.session,
              s.kind != .raceDay else { return nil }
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
            let fin = s.totalWeeks.map { _ in s.baseWeeks + s.specificWeeks } ?? 16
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

    // MARK: - Le jour de la course

    /// Un profil dont la course tombe un jour précis de la semaine : le programme part le lundi
    /// 4 janvier 2027, et la course a lieu `jour` (0 = lundi, 6 = dimanche) de la semaine `semaines`.
    @MainActor
    private func profilAvecCourse(jour: Int, semaines: Int, objectif: GoalType = .race,
                                  distance: RaceDistance = .marathon) -> UserProfile {
        var calendrier = Calendar.current
        calendrier.firstWeekday = 2
        let lundi = calendrier.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 12))!
        let p = profil(objectif: objectif, distance: distance, plusLongueSortie: .de5a10)
        p.programStartDate = lundi
        p.raceDate = calendrier.date(byAdding: .day, value: 7 * (semaines - 1) + jour, to: lundi)
        return p
    }

    @MainActor
    private func semaine(_ n: Int, _ p: UserProfile) -> [PlannedDay] {
        AdaptivePlanEngine.generateWeekSessions(weekNumber: n, tier: 1, profile: p)
    }

    /// LE MATIN D'UN MARATHON COURU UN DIMANCHE, le plan affichait « Sortie courte, décharge avant
    /// l'objectif » de 90 minutes. Le jour J porte maintenant la course, la veille est un repos, et
    /// la course n'apparaît dans aucune autre semaine.
    @MainActor
    func testLeJourDeLaCourseEstDansLePlan() {
        let p = profilAvecCourse(jour: 6, semaines: 9)
        XCTAssertEqual(forme(p).totalWeeks, 9, "la course tombe dans la dernière semaine du programme")

        let derniere = semaine(9, p)
        XCTAssertEqual(derniere[6].session?.kind, .raceDay, "le dimanche de la course porte la course")
        XCTAssertNil(derniere[5].session, "la veille de la course est un repos")
        XCTAssertEqual(derniere.filter { $0.session?.kind == .raceDay }.count, 1)

        // La durée est celle d'un marathon à son allure de course, pas celle d'un footing.
        let minutes = derniere[6].session?.durationMinutes ?? 0
        XCTAssertGreaterThan(minutes, 150, "un marathon en \(minutes) min")
        XCTAssertLessThan(minutes, 360, "un marathon en \(minutes) min")

        for n in 1..<9 {
            XCTAssertFalse(semaine(n, p).contains { $0.session?.kind == .raceDay },
                           "S\(n) porte une course qui n'a pas lieu cette semaine-là")
        }
    }

    /// UNE COURSE LE SAMEDI ÉTAIT SUIVIE D'UNE SORTIE DE 15 KM LE DIMANCHE. Plus rien après la course.
    @MainActor
    func testRienApresLaCourse() {
        let p = profilAvecCourse(jour: 5, semaines: 10)
        let derniere = semaine(10, p)
        XCTAssertEqual(derniere[5].session?.kind, .raceDay)
        XCTAssertNil(derniere[6].session, "le lendemain de la course, rien")
        XCTAssertNil(derniere[4].session, "la veille, rien")
    }

    /// La semaine de course est plus légère que la semaine d'affûtage qui la précède : chaque séance
    /// qui précède la veille est raccourcie.
    @MainActor
    func testLaSemaineDeCourseEstPlusLegereQueLaPrecedente() {
        let p = profilAvecCourse(jour: 6, semaines: 12)
        let avant = semaine(11, p)
        let derniere = semaine(12, p)
        for jour in 0..<5 {
            guard let s = derniere[jour].session, let reference = avant[jour].session,
                  s.kind == reference.kind else { continue }
            XCTAssertLessThan(s.durationMinutes, reference.durationMinutes,
                              "jour \(jour) : \(s.durationMinutes) min en semaine de course contre \(reference.durationMinutes) avant")
        }
    }

    /// Une course un lundi : sa veille est le dimanche de la semaine d'avant.
    @MainActor
    func testUneCourseLeLundiReposeLeDimancheDAvant() {
        let p = profilAvecCourse(jour: 0, semaines: 10)
        XCTAssertNil(semaine(9, p)[6].session, "le dimanche qui précède une course du lundi est un repos")
        let derniere = semaine(10, p)
        XCTAssertEqual(derniere[0].session?.kind, .raceDay)
        XCTAssertTrue(derniere.dropFirst().allSatisfy { $0.session == nil }, "rien après une course du lundi")
    }

    /// L'ultra aussi : le jour J porte la course, au temps d'effort prévu.
    @MainActor
    func testLeJourDeLUltraEstDansLePlan() {
        let p = profilAvecCourse(jour: 6, semaines: 16, objectif: .ultraTrail, distance: .ultra50)
        p.raceElevationGainM = 2500
        let derniere = semaine(16, p)
        XCTAssertEqual(derniere[6].session?.kind, .raceDay)
        XCTAssertEqual(derniere[6].session?.durationMinutes,
                       Int((AdaptivePlanEngine.tempsDeffortCourse(p) / 60).rounded()))
    }

    /// HYROX, triathlon et duathlon gardent leur semaine : leur jour J n'est pas une course à pied.
    @MainActor
    func testHyroxNeRecoitPasDeJourDeCourseAPied() {
        let p = profilAvecCourse(jour: 6, semaines: 12, objectif: .hyrox)
        XCTAssertFalse(semaine(12, p).contains { $0.session?.kind == .raceDay })
    }

    // MARK: - La course qui arrive trop tôt

    private let lundi4Janvier = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 12))!

    private func dans(_ semaines: Int) -> Date {
        Calendar.current.date(byAdding: .weekOfYear, value: semaines, to: lundi4Janvier)!
    }

    /// LE CAS DE L'AUDIT : une débutante qui court 3 km, un marathon dans huit semaines. Le plan était
    /// recalé sans un mot. Il est maintenant signalé, avec le pic que le plan atteindra vraiment.
    func testUnMarathonDansHuitSemainesPourUneDebutanteEstSignale() {
        let a = ProgrammePourUneCourse.avertissement(distanceKm: 42.195, dateDeCourse: dans(8),
                                                     departKm: 3, maintenant: lundi4Janvier)
        XCTAssertNotNil(a)
        XCTAssertLessThan(a?.picKm ?? 99, 10, "le plan ne peut pas l'amener au-delà de quelques kilomètres")
        XCTAssertEqual(a?.minimumKm ?? 0, 42.195 / 2, accuracy: 0.01)
    }

    /// Le garde-fou ne sonne pas quand le programme peut y mener : il protège, il ne décourage pas.
    func testUneCoursePreparableNEstPasSignalee() {
        let cas: [(Double, Int, Double, String)] = [
            (42.195, 16, 15, "marathon à 16 semaines pour qui court déjà 15 km"),
            (42.195, 20, 10, "marathon à 20 semaines pour une confirmée"),
            (21.0975, 12, 10, "semi à 12 semaines pour une confirmée"),
            (10, 8, 5, "10 km à 8 semaines pour une intermédiaire"),
            (5, 4, 3, "5 km à 4 semaines pour une débutante"),
        ]
        for (km, semaines, depart, nom) in cas {
            XCTAssertNil(ProgrammePourUneCourse.avertissement(distanceKm: km, dateDeCourse: dans(semaines),
                                                              departKm: depart, maintenant: lundi4Janvier),
                         nom)
        }
    }

    /// Une date passée n'est pas une course à préparer : pas d'avertissement, pas de calcul.
    func testUneDatePasseeNAvertitPas() {
        XCTAssertNil(ProgrammePourUneCourse.avertissement(distanceKm: 42.195, dateDeCourse: dans(-1),
                                                          departKm: 3, maintenant: lundi4Janvier))
    }

    /// LA FONCTION PURE DIT CE QUE LE PLAN AFFICHE. L'avertissement parle du pic que le programme
    /// atteindra : il doit être celui des séances réellement générées, pas une seconde formule.
    @MainActor
    func testLaSortieLonguePureEstCelleDuPlan() {
        for (distance, semaines, depart) in [(RaceDistance.marathon, 16, PlusLongueSortie.de10a15),
                                             (.semi, 11, .de5a10), (.k10, 9, .de3a5)] {
            let p = profil(distance: distance, semainesAvantLaCourse: semaines, plusLongueSortie: depart)
            let s = forme(p)
            guard let total = s.totalWeeks, let km = distance.km else { return XCTFail("plan daté attendu") }
            for n in 1..<total {
                guard let affichee = sortieLongueKm(semaine: n, p) else { continue }
                let pure = AdaptivePlanEngine.sortieLongueRouteKm(semaine: n, shape: s, raceKm: km, departKm: depart.km)
                XCTAssertEqual(affichee, max(pure, plancherKm(p)), accuracy: 0.15,
                               "\(distance) S\(n) : \(affichee) km affichés, \(pure) km calculés")
            }
        }
    }

    // MARK: - La blessure

    @MainActor
    private func profilBlesse(_ quand: AncienneteBlessure?, zone: String = "knee") -> UserProfile {
        let p = profil(distance: .marathon, semainesAvantLaCourse: 16, plusLongueSortie: .de5a10)
        p.injuryArea = zone
        p.injuryWhen = quand?.rawValue
        return p
    }

    /// La semaine du bloc spécifique : celle qui porte le fractionné VMA et le tempo.
    @MainActor
    private func semaineSpecifique(_ p: UserProfile) -> [PlannedDay] {
        let s = forme(p)
        let n = (s.baseWeeks + 1...s.baseWeeks + s.specificWeeks)
            .first { AdaptivePlanEngine.trainingBlock(forWeek: $0, shape: s) == .specifique } ?? s.baseWeeks + 1
        return AdaptivePlanEngine.generateWeekSessions(weekNumber: n, tier: 1, profile: p)
    }

    private func dures(_ semaine: [PlannedDay]) -> [WorkoutSession] {
        semaine.compactMap(\.session).filter { s in
            s.role == .speed && (s.kind?.disciplines.contains { $0.wearsShoes } ?? true)
        }
    }

    /// UNE DOULEUR ACTUELLE AU GENOU recevait ses deux heures de sortie longue et des 800 m à allure
    /// VMA « en Z2-3 ». Plus de fractionné, et une sortie longue raccourcie d'un tiers environ.
    @MainActor
    func testUneDouleurActuelleRetireLeFractionneEtRaccourcitLaSortieLongue() {
        let saine = semaineSpecifique(profil(distance: .marathon, semainesAvantLaCourse: 16, plusLongueSortie: .de5a10))
        let blessee = semaineSpecifique(profilBlesse(.enCours))
        XCTAssertFalse(dures(saine).isEmpty, "le témoin doit avoir du fractionné")
        XCTAssertTrue(dures(blessee).isEmpty, "une douleur actuelle retire le fractionné")
        XCTAssertFalse(blessee.contains { $0.session?.intervals != nil }, "aucune répétition ne reste")

        let longue: ([PlannedDay]) -> Int = { $0.compactMap(\.session).filter { $0.role == .longRun }.map(\.durationMinutes).max() ?? 0 }
        XCTAssertLessThanOrEqual(Double(longue(blessee)), Double(longue(saine)) * 0.7 + 1)
        // Et chaque séance qui change dit pourquoi.
        XCTAssertTrue(blessee.compactMap(\.session).allSatisfy { $0.adaptationNote != nil })
    }

    /// Une blessure récente mais calmée (moins de trois mois) : le fractionné est remplacé, la
    /// sortie longue ne bouge pas.
    @MainActor
    func testUneBlessureRecenteRemplaceLeFractionneSansToucherLaSortieLongue() {
        let saine = semaineSpecifique(profil(distance: .marathon, semainesAvantLaCourse: 16, plusLongueSortie: .de5a10))
        let recente = semaineSpecifique(profilBlesse(.moinsDe3Mois))
        XCTAssertTrue(dures(recente).isEmpty)
        let longue: ([PlannedDay]) -> Int = { $0.compactMap(\.session).filter { $0.role == .longRun }.map(\.durationMinutes).max() ?? 0 }
        XCTAssertEqual(longue(recente), longue(saine))
    }

    /// UNE ZONE SIGNALÉE AU COACH EST UNE DOULEUR D'AUJOURD'HUI. Une ancienneté « plus d'un an » restée
    /// d'une ancienne inscription laissait le plan intact, et le coach annonçait l'inverse.
    @MainActor
    func testUneZoneSignaleeAuCoachAllegeMemeAvecUneVieilleAnciennete() {
        let p = profilBlesse(.plusDUnAn, zone: "knee")
        p.programPhase = .active
        _ = AdaptivePlanEngine.applyCoachAction(.sensitiveArea("ankle"), to: p)
        XCTAssertEqual(p.injuryWhen, AncienneteBlessure.enCours.rawValue)
        XCTAssertTrue(dures(semaineSpecifique(p)).isEmpty)
    }
}
