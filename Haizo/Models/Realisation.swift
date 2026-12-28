import Foundation

/// LA NOTE DE RÉALISATION D'UNE SÉANCE : à quel point la sortie a suivi ce que le plan demandait
/// (27 décembre 2026, demandée « comme sur les plans Garmin »).
///
/// # LA RÈGLE, ET D'OÙ ELLE VIENT
///
/// Garmin publie le principe de sa note d'exécution : la part du temps passée dans la cible de
/// chaque étape, en pour cent, et trois bandes (de 0 à 33, de 34 à 66, de 67 à 100). Son exemple :
/// une heure prévue dans une fourchette d'allure, cinquante minutes dedans, 83 %. Sa pondération
/// exacte des étapes n'est pas publiée. Celle de Haizo est écrite ici, en entier :
///
///   note = secondes dans la fourchette
///          / (dans la fourchette + trop vite + trop lent + prévu et pas couru)
///
/// - **La fourchette** est l'allure cible de la séance, plus ou moins `PaceWindow.toleranceSecPerKm`
///   (vingt secondes au kilomètre). C'est la même que celle de l'écran de course et de la voix :
///   la note ne peut pas reprocher ce que l'écran affichait en vert.
/// - **Une séance continue** (footing, sortie longue, tempo) se juge seconde par seconde, sur
///   l'allure des trente dernières secondes, comme l'écran.
/// - **Une séance fractionnée** se juge répétition par répétition, sur l'allure moyenne de chacune.
///   Une fenêtre glissante y serait injuste : pendant les trente premières secondes d'une
///   répétition, elle contient encore la récupération, et une 200 m courue parfaitement serait
///   notée « trop lent ». L'échauffement, les récupérations et le retour au calme ne comptent pas :
///   ils sont voulus hors allure cible (Garmin, lui, leur donne un poids réduit ou nul).
/// - **Ce qui était prévu et n'a pas été couru** compte comme hors cible : une heure prévue,
///   trente minutes parfaites puis l'arrêt, 50 %. Courir plus longtemps que prévu ne retire rien.
/// - **Les secondes sans allure lisible** (les dix premières, un arrêt au feu sans pause
///   automatique, le signal perdu) ne comptent ni pour ni contre : elles ont été courues, mais
///   rien ne dit à quelle allure.
///
/// # QUAND IL N'Y A PAS DE NOTE
///
/// `bilan` rend `nil`, et l'écran ne montre rien, plutôt qu'une note qui ne voudrait rien dire :
/// - à vélo, en natation, en trail : la séance du jour est une séance de course à pied, ou une
///   allure n'y veut rien dire (la même foulée donne 4:20 sur le plat et 9:30 dans une côte) ;
/// - un jour de repos, une course libre, une séance sans allure cible lisible ;
/// - moins d'une minute jugée : un départ annulé n'est pas une séance ratée ;
/// - une sortie reçue de la montre, importée de Santé ou de Strava, saisie à la main : la note se
///   mesure PENDANT la course, étape par étape, et ces sorties n'en portent pas le détail.
struct Realisation: Codable, Equatable {
    var secondesDansLaCible: Int
    var secondesTropVite: Int
    var secondesTropLent: Int
    /// La fin d'une séance arrêtée avant l'heure, les répétitions jamais commencées.
    var secondesNonCourues: Int
    /// L'allure cible, en secondes par kilomètre. La fourchette s'en déduit avec la tolérance.
    var cibleSecParKm: Int
    /// Une séance fractionnée : les répétitions courues dans la fourchette, et celles prévues.
    /// Nil pour une séance continue.
    var repetitionsDansLaCible: Int?
    var repetitionsPrevues: Int?

    init(secondesDansLaCible: Int, secondesTropVite: Int, secondesTropLent: Int,
         secondesNonCourues: Int, cibleSecParKm: Int,
         repetitionsDansLaCible: Int? = nil, repetitionsPrevues: Int? = nil) {
        self.secondesDansLaCible = secondesDansLaCible
        self.secondesTropVite = secondesTropVite
        self.secondesTropLent = secondesTropLent
        self.secondesNonCourues = secondesNonCourues
        self.cibleSecParKm = cibleSecParKm
        self.repetitionsDansLaCible = repetitionsDansLaCible
        self.repetitionsPrevues = repetitionsPrevues
    }

    /// Rien que des `decodeIfPresent` : cette note est ENREGISTRÉE avec la sortie, et le décodeur
    /// de SwiftData arrête le processus sur un `decode` dont la clé manque (voir `Session.swift`).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        secondesDansLaCible = try c.decodeIfPresent(Int.self, forKey: .secondesDansLaCible) ?? 0
        secondesTropVite = try c.decodeIfPresent(Int.self, forKey: .secondesTropVite) ?? 0
        secondesTropLent = try c.decodeIfPresent(Int.self, forKey: .secondesTropLent) ?? 0
        secondesNonCourues = try c.decodeIfPresent(Int.self, forKey: .secondesNonCourues) ?? 0
        cibleSecParKm = try c.decodeIfPresent(Int.self, forKey: .cibleSecParKm) ?? 0
        repetitionsDansLaCible = try c.decodeIfPresent(Int.self, forKey: .repetitionsDansLaCible)
        repetitionsPrevues = try c.decodeIfPresent(Int.self, forKey: .repetitionsPrevues)
    }

    private enum CodingKeys: String, CodingKey {
        case secondesDansLaCible, secondesTropVite, secondesTropLent, secondesNonCourues
        case cibleSecParKm, repetitionsDansLaCible, repetitionsPrevues
    }

    /// La note, de 0 à 100.
    var note: Int {
        let total = secondesDansLaCible + secondesTropVite + secondesTropLent + secondesNonCourues
        guard total > 0 else { return 0 }
        return Int((Double(secondesDansLaCible) * 100 / Double(total)).rounded())
    }

    /// Les trois bandes de Garmin, avec des mots plutôt qu'un jugement de couleur.
    enum Niveau: Equatable {
        case bienTenue, enPartie, peuTenue
    }

    static let seuilBienTenue = 67
    static let seuilEnPartie = 34

    var niveau: Niveau { Self.niveau(note: note) }

    /// La bande d'une note, partagée avec le bilan d'une séance HYROX (`BilanHyrox`).
    static func niveau(note: Int) -> Niveau {
        if note >= seuilBienTenue { return .bienTenue }
        if note >= seuilEnPartie { return .enPartie }
        return .peuTenue
    }

    /// La fourchette, bornes comprises, en secondes par kilomètre : la plus rapide d'abord.
    var fourchette: (rapide: Int, lente: Int) {
        let tolerance = Int(PaceWindow.toleranceSecPerKm)
        return (max(0, cibleSecParKm - tolerance), cibleSecParKm + tolerance)
    }

    /// Une séance se juge-t-elle par répétitions ?
    var parRepetitions: Bool { repetitionsPrevues != nil }
}

// MARK: - Le compte, pendant la course

extension Realisation {
    /// Ce que la course en direct accumule. Pur et sans horloge : `LiveRunViewModel` lui passe le
    /// temps écoulé entre deux tours et ce que l'écran affiche à cet instant.
    struct Compteur: Equatable {
        private(set) var dansLaCible: Double = 0
        private(set) var tropVite: Double = 0
        private(set) var tropLent: Double = 0
        /// Courues, mais sans allure lisible : ni pour, ni contre.
        private(set) var sansMesure: Double = 0
        private(set) var repetitionsCourues = 0
        private(set) var repetitionsDansLaCible = 0

        /// Les secondes jugées, pour ou contre.
        var secondesJugees: Double { dansLaCible + tropVite + tropLent }

        /// Un pas de temps d'une séance continue, jugé comme l'écran le juge à cet instant.
        mutating func compter(_ position: PaceWindow.Standing, secondes: Double) {
            guard secondes > 0 else { return }
            switch position {
            case .onTarget: dansLaCible += secondes
            case .tooFast: tropVite += secondes
            case .tooSlow: tropLent += secondes
            case .unknown: sansMesure += secondes
            }
        }

        /// Une répétition terminée, jugée sur son allure moyenne.
        mutating func compterUneRepetition(secondes: Double, km: Double, cibleSecParKm: Double) {
            guard secondes > 0 else { return }
            repetitionsCourues += 1
            let allure: Double? = km > 0 ? secondes / km : nil
            switch PaceWindow.standing(secPerKm: allure, target: cibleSecParKm) {
            case .onTarget:
                dansLaCible += secondes
                repetitionsDansLaCible += 1
            case .tooFast: tropVite += secondes
            case .tooSlow: tropLent += secondes
            case .unknown: sansMesure += secondes
            }
        }
    }

    /// Moins d'une minute jugée : pas de note.
    static let minimumJuge: Double = 60

    /// Le bilan de la séance, ou nil quand elle ne se note pas (voir l'en-tête).
    static func bilan(_ compteur: Compteur, seance: WorkoutSession, discipline: Discipline) -> Realisation? {
        guard discipline.completesRunningPlan, discipline.followsPaceTargets,
              seance.kind != .rest, seance.durationMinutes > 0,
              let cible = PaceModel.parseSecPerKm(seance.pace), cible > 0,
              compteur.secondesJugees >= minimumJuge
        else { return nil }

        if let structure = seance.intervalStructure {
            let manquantes = max(0, structure.reps - compteur.repetitionsCourues)
            let nonCourues = Double(manquantes) * structure.repKm * cible
            return Realisation(secondesDansLaCible: Int(compteur.dansLaCible.rounded()),
                               secondesTropVite: Int(compteur.tropVite.rounded()),
                               secondesTropLent: Int(compteur.tropLent.rounded()),
                               secondesNonCourues: Int(nonCourues.rounded()),
                               cibleSecParKm: Int(cible.rounded()),
                               repetitionsDansLaCible: compteur.repetitionsDansLaCible,
                               repetitionsPrevues: structure.reps)
        }

        let prevues = Double(seance.durationMinutes * 60)
        let courues = compteur.secondesJugees + compteur.sansMesure
        return Realisation(secondesDansLaCible: Int(compteur.dansLaCible.rounded()),
                           secondesTropVite: Int(compteur.tropVite.rounded()),
                           secondesTropLent: Int(compteur.tropLent.rounded()),
                           secondesNonCourues: Int(max(0, prevues - courues).rounded()),
                           cibleSecParKm: Int(cible.rounded()))
    }
}

// MARK: - Ce que l'écran en dit

extension Realisation {
    /// Le mot de la bande. Pas de couleur de jugement : le design de Haizo n'en a pas, et une
    /// séance « peu tenue » un jour de jambes lourdes n'appelle pas du rouge.
    var libelleDuNiveau: String { Self.libelle(niveau) }

    static func libelle(_ niveau: Niveau) -> String {
        switch niveau {
        case .bienTenue: return String(localized: "Bien tenue")
        case .enPartie: return String(localized: "En partie tenue")
        case .peuTenue: return String(localized: "Peu tenue")
        }
    }

    /// « Fourchette : 5:58 à 6:38 /km ».
    var libelleDeLaFourchette: String {
        let (rapide, lente) = fourchette
        return String(localized: "Fourchette : \(PaceModel.paceText(Double(rapide))) à \(PaceModel.paceText(Double(lente))) /km")
    }

    /// Le détail, une ligne par mesure non nulle. Une séance fractionnée se dit en répétitions,
    /// qui est la façon dont on la raconte ; une séance continue, en temps.
    var lignesDuDetail: [String] {
        if let prevues = repetitionsPrevues {
            var lignes = [String(localized: "Répétitions dans ta fourchette : \(repetitionsDansLaCible ?? 0) sur \(prevues)")]
            if secondesNonCourues > 0 {
                lignes.append(String(localized: "Pas couru : \(Self.duree(secondesNonCourues))"))
            }
            return lignes
        }
        var lignes = [String(localized: "Dans ta fourchette : \(Self.duree(secondesDansLaCible))")]
        if secondesTropVite > 0 { lignes.append(String(localized: "Trop vite : \(Self.duree(secondesTropVite))")) }
        if secondesTropLent > 0 { lignes.append(String(localized: "Trop lent : \(Self.duree(secondesTropLent))")) }
        if secondesNonCourues > 0 { lignes.append(String(localized: "Pas couru : \(Self.duree(secondesNonCourues))")) }
        return lignes
    }

    /// « 45 s » sous la minute, « 12 min » au-delà, arrondi à la minute.
    static func duree(_ secondes: Int) -> String {
        if secondes < 60 { return String(localized: "\(secondes) s") }
        return String(localized: "\(Int((Double(secondes) / 60).rounded())) min")
    }
}
