import Foundation

// LE CHRONO HYROX (28 décembre 2026).
//
// # POURQUOI
//
// Strava a fait de HYROX un type d'activité le 19 novembre 2026 : on y saisit des exercices, avec
// poids et répétitions, et un « suivi de circuit » est annoncé pour 2027. Rien d'étape par étape,
// rien sur la Roxzone. Haizo prescrivait déjà la course compromise et la simulation, mais l'écran
// de course les traitait comme un fractionné : huit minutes d'échauffement, des « répétitions »
// d'un kilomètre et quatre-vingt-dix secondes de « récupération » — la station n'existait pas.
//
// Le chrono suit la séance comme l'épreuve se court : un kilomètre, la Roxzone, la station, et
// ainsi de suite. Chaque étape a son temps, et sa cible quand la séance se court à l'allure de
// l'épreuve.
//
// # CE QUI EST PUR ICI, ET CE QUI NE L'EST PAS
//
// `ChronoHyrox` (les étapes et leurs cibles), `SuiviHyrox` (la machine à étapes, qui reçoit le
// temps de course et la distance sans jamais lire d'horloge) et `BilanHyrox` (ce qu'une séance
// enregistrée dit) sont des valeurs, éprouvées par `ChronoHyroxTests`. L'écran et le GPS vivent
// dans `LiveRunViewModel`.

// MARK: - Les médianes de référence

/// LES MÉDIANES DONT LES CIBLES DES STATIONS SONT TIRÉES.
///
/// Source : athlete.tools, HYROX Paris 2025, « medians from anonymised public results indexed
/// through Pyrox », relevé le 28 décembre 2026. Ce sont des médianes indépendantes par segment :
/// elles ne s'additionnent pas exactement au temps final médian, et la page le dit.
///
/// - Femmes Open : 1 462 résultats ; seuls les TOTAUX sont publiés (courses 47:43, stations 42:09,
///   Roxzone 7:16, temps final 1:37:34).
/// - Hommes Open : 3 336 résultats ; le détail station par station est publié.
///
/// CE QUE CE CHOIX COÛTE, DIT EN CLAIR : faute de détail publié pour les femmes, la RÉPARTITION du
/// temps de stations entre les huit stations vient des médianes hommes ; seul le TOTAL vient des
/// médianes femmes. Les charges diffèrent (un sled push à 102 kg et non 152), donc la répartition
/// réelle des femmes peut s'écarter de celle-ci. C'est une cible d'entraînement, pas une prédiction.
enum RepartitionHyrox {
    static let source = "HYROX Paris 2025"

    struct Totaux: Equatable {
        let courses: Int
        let stations: Int
        let roxzone: Int
        var total: Int { courses + stations + roxzone }
    }

    static let femmes = Totaux(courses: 47 * 60 + 43, stations: 42 * 60 + 9, roxzone: 7 * 60 + 16)
    static let hommes = Totaux(courses: 41 * 60 + 29, stations: 38 * 60 + 32, roxzone: 6 * 60 + 27)

    /// Les médianes des huit stations, Hommes Open, Paris 2025, en secondes. Elles ne servent qu'à
    /// RÉPARTIR un total de stations entre les stations (voir l'en-tête).
    static let medianesDesStations: [ProgrammeHyrox.Station: Int] = [
        .skiErg: 4 * 60 + 27, .sledPush: 3 * 60 + 22, .sledPull: 5 * 60 + 24,
        .burpeeBroadJumps: 5 * 60 + 29, .rameur: 4 * 60 + 44, .farmersCarry: 1 * 60 + 59,
        .fentesSandbag: 5 * 60 + 30, .wallBalls: 7 * 60 + 12,
    ]

    static func totaux(_ division: HyroxDivision?) -> Totaux {
        switch division {
        case .hommes, .hommesPro: return hommes
        default: return femmes
        }
    }

    /// La part d'une station dans le temps de stations.
    static func part(de station: ProgrammeHyrox.Station) -> Double {
        let somme = medianesDesStations.values.reduce(0, +)
        return Double(medianesDesStations[station] ?? 0) / Double(max(1, somme))
    }

    /// Le temps cible d'une station ENTIÈRE, en secondes, pour un objectif donné (nil : la médiane).
    static func cibleDeStation(_ station: ProgrammeHyrox.Station, division: HyroxDivision?,
                               objectifSecondes: Int?) -> Double {
        let t = totaux(division)
        return part(de: station) * Double(t.stations) * facteur(division: division, objectifSecondes: objectifSecondes)
    }

    /// La cible d'UN passage en Roxzone : le huitième de la Roxzone médiane, à l'échelle de l'objectif.
    static func cibleDeRoxzone(division: HyroxDivision?, objectifSecondes: Int?) -> Double {
        Double(totaux(division).roxzone) / Double(ChargesHyrox.Format.segmentsDeCourse)
            * facteur(division: division, objectifSecondes: objectifSecondes)
    }

    /// L'objectif rapporté au temps médian de la division : 0,9 pour qui vise 10 % plus vite.
    static func facteur(division: HyroxDivision?, objectifSecondes: Int?) -> Double {
        guard let objectifSecondes, objectifSecondes > 0 else { return 1 }
        return Double(objectifSecondes) / Double(totaux(division).total)
    }
}

// MARK: - Les étapes d'une séance

/// LES ÉTAPES D'UNE COURSE COMPROMISE OU D'UNE SIMULATION, avec leurs cibles.
struct ChronoHyrox: Equatable {
    enum Genre: String, Codable, Equatable {
        case course, roxzone, station
    }

    struct Etape: Equatable {
        let genre: Genre
        /// La station, pour une station ; celle qui suit, pour une Roxzone ; nil pour une course.
        let station: ProgrammeHyrox.Station?
        /// La distance d'une course, en mètres. 0 pour les autres étapes.
        let metres: Int
        /// « Course 2 », « SkiErg », « Roxzone ».
        let libelle: String
        /// « 1 km », « 750 m · 102 kg », « vers le sled push ».
        let detail: String
        /// Nil quand la séance ne se court pas à l'allure de l'épreuve, ou que la station est
        /// remplacée par un autre geste : une cible tirée de l'épreuve n'y voudrait rien dire.
        let cibleSecondes: Int?
        /// Les allers d'un sled, pour les compter à l'écran. Nil pour les autres stations.
        let allers: Int?
    }

    let etapes: [Etape]
    let tours: Int
    /// La séance se court-elle à l'allure de l'épreuve ? Sinon, aucune cible : on mesure.
    let avecCibles: Bool
    /// L'objectif d'où viennent les cibles des stations ; nil : la médiane de la division.
    let objectifSecondes: Int?

    /// Le temps visé d'un objectif HYROX, en secondes : `raceChrono` (« 1:25 » ou « 1:25:00 »).
    /// Nil hors objectif HYROX, ou pour un temps hors de ce qu'une épreuve peut durer : une saisie
    /// aberrante ne doit pas fabriquer des cibles aberrantes.
    static func objectif(du profil: UserProfile) -> Int? {
        guard profil.goalId == .hyrox, let texte = profil.raceChrono,
              let secondes = PaceModel.parseChronoSeconds(texte, distance: nil),
              secondes >= 45 * 60, secondes <= 4 * 3600 else { return nil }
        return Int(secondes)
    }

    /// Le chrono de la séance du jour pour ce profil, ou nil quand elle ne se suit pas ainsi.
    static func pour(seance: WorkoutSession, profil: UserProfile) -> ChronoHyrox? {
        pour(seance: seance, division: profil.hyroxDivision.flatMap(HyroxDivision.init(rawValue:)),
             materiel: MaterielHyrox.du(profil), objectifSecondes: objectif(du: profil))
    }

    static func seSuit(_ seance: WorkoutSession) -> Bool {
        seance.kind == .hyroxCourseCompromise || seance.kind == .hyroxSimulation
    }

    /// Les étapes de la séance, dans l'ordre où elles se courent. Nil pour une autre séance.
    ///
    /// Les stations, leur part et la charge viennent de `ProgrammeHyrox.courseCompromise`, comme la
    /// fiche de la séance : le chrono suit exactement ce que la fiche prescrit.
    static func pour(seance: WorkoutSession, division: HyroxDivision?, materiel: MaterielHyrox,
                     objectifSecondes: Int?) -> ChronoHyrox? {
        guard seSuit(seance) else { return nil }
        let c = ProgrammeHyrox.courseCompromise(phase: seance.phaseHyrox ?? .specifique,
                                                palier: seance.palierHyrox ?? 0,
                                                simulation: seance.kind == .hyroxSimulation)
        let stations = Array(c.stations.prefix(seance.intervals?.reps ?? c.tours))
        guard !stations.isEmpty else { return nil }
        let avecCibles = c.allure == .epreuve
        let allure = PaceModel.parseSecPerKm(seance.pace)
        let charges = division?.charges
        let metres = ChargesHyrox.Format.courseParSegmentM
        let rox = Int(RepartitionHyrox.cibleDeRoxzone(division: division, objectifSecondes: objectifSecondes).rounded())

        var etapes: [Etape] = []
        for (rang, station) in stations.enumerated() {
            let cibleCourse = avecCibles ? allure.map { Int(($0 * Double(metres) / 1000).rounded()) } : nil
            etapes.append(Etape(genre: .course, station: nil, metres: metres,
                                libelle: String(localized: "Course \(rang + 1)"),
                                detail: String(localized: "1 km"),
                                cibleSecondes: cibleCourse, allers: nil))
            etapes.append(Etape(genre: .roxzone, station: station, metres: 0,
                                libelle: String(localized: "Roxzone"),
                                detail: station.nom(materiel),
                                cibleSecondes: avecCibles ? rox : nil, allers: nil))

            let quantite = station.quantite(c.part)
            let remplacee = station.remplacement(materiel) != nil
            var detail = station.texte(quantite: quantite, materiel: materiel)
            if !remplacee, c.intensite == .chargeDeCourse, let kilos = charges?.charge(de: station) {
                detail += " · \(kilos)"
            }
            var cible: Int?
            if avecCibles, !remplacee {
                let entiere = Double(station.deLEpreuve.quantite)
                let parEntiere = RepartitionHyrox.cibleDeStation(station, division: division,
                                                                 objectifSecondes: objectifSecondes)
                cible = Int((parEntiere * Double(quantite) / max(1, entiere)).rounded())
            }
            let allers = (station == .sledPush || station == .sledPull) && !remplacee ? quantite : nil
            etapes.append(Etape(genre: .station, station: station, metres: 0,
                                libelle: station.nom(materiel), detail: detail,
                                cibleSecondes: cible, allers: allers))
        }
        return ChronoHyrox(etapes: etapes, tours: stations.count, avecCibles: avecCibles,
                           objectifSecondes: objectifSecondes)
    }
}

// MARK: - Ce qui est enregistré

/// LE TEMPS D'UNE ÉTAPE, tel qu'il est enregistré avec la sortie (`RunRecord.etapesHyrox`).
///
/// Toutes les étapes prévues sont enregistrées, faites ou non : une séance arrêtée au troisième tour
/// dit aussi ce qu'il restait, et le bilan le compte.
struct TempsDEtape: Codable, Equatable {
    var genre: ChronoHyrox.Genre
    /// `ProgrammeHyrox.Station.rawValue`, pour une station ou la Roxzone qui la précède.
    var station: Int?
    var libelle: String
    var secondes: Int
    var cibleSecondes: Int?
    var faite: Bool

    init(genre: ChronoHyrox.Genre, station: Int?, libelle: String, secondes: Int,
         cibleSecondes: Int?, faite: Bool) {
        self.genre = genre
        self.station = station
        self.libelle = libelle
        self.secondes = secondes
        self.cibleSecondes = cibleSecondes
        self.faite = faite
    }

    /// Rien que des `decodeIfPresent` : ce relevé est ENREGISTRÉ (voir `Session.swift`). Un genre
    /// inconnu, venu d'une version plus récente, se relit comme une course plutôt que d'arrêter tout.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let brut = try c.decodeIfPresent(String.self, forKey: .genre) ?? ChronoHyrox.Genre.course.rawValue
        genre = ChronoHyrox.Genre(rawValue: brut) ?? .course
        station = try c.decodeIfPresent(Int.self, forKey: .station)
        libelle = try c.decodeIfPresent(String.self, forKey: .libelle) ?? ""
        secondes = try c.decodeIfPresent(Int.self, forKey: .secondes) ?? 0
        cibleSecondes = try c.decodeIfPresent(Int.self, forKey: .cibleSecondes)
        faite = try c.decodeIfPresent(Bool.self, forKey: .faite) ?? false
    }

    private enum CodingKeys: String, CodingKey {
        case genre, station, libelle, secondes, cibleSecondes, faite
    }

    /// L'écart à la cible, en secondes : positif quand c'est plus long que prévu.
    var ecart: Int? {
        guard faite, let cibleSecondes else { return nil }
        return secondes - cibleSecondes
    }
}

// MARK: - Le suivi, pendant la séance

/// LA MACHINE À ÉTAPES. Elle ne lit aucune horloge : on lui passe le temps de course (pauses
/// exclues) et la distance GPS, ce qui la rend éprouvable seconde par seconde.
///
/// - Une COURSE se termine quand le GPS a couvert sa distance depuis son départ, ou d'un toucher
///   (« Kilomètre fait ») : en salle, sur un tapis, le GPS ne voit rien.
/// - La ROXZONE part toute seule à la fin de la course, et se termine quand la station commence.
/// - Une STATION commence et se termine d'un toucher. Sur un sled, on compte les allers.
/// - Le temps entre la fin d'une station et le départ de la course suivante compte dans la course :
///   le chrono ne peut pas deviner le premier pas.
struct SuiviHyrox: Equatable {
    let chrono: ChronoHyrox
    private(set) var rang = 0
    private(set) var debutDeLEtape: Double = 0
    private(set) var kmAuDepart: Double = 0
    private(set) var temps: [Int?]
    private(set) var allerEnCours = 1

    init(chrono: ChronoHyrox) {
        self.chrono = chrono
        self.temps = Array(repeating: nil, count: chrono.etapes.count)
    }

    var etapeEnCours: ChronoHyrox.Etape? {
        chrono.etapes.indices.contains(rang) ? chrono.etapes[rang] : nil
    }

    var termine: Bool { rang >= chrono.etapes.count }

    /// Le tour de l'étape en cours, de 1 au nombre de tours.
    var tour: Int { min(chrono.tours, rang / 3 + 1) }

    /// Le temps de l'étape en cours, à cet instant.
    func secondesDeLEtape(a ecoule: Double) -> Int { Int(max(0, ecoule - debutDeLEtape)) }

    /// Les mètres de course restant dans le kilomètre en cours. Nil hors course.
    func metresRestants(distanceKm: Double) -> Int? {
        guard let e = etapeEnCours, e.genre == .course else { return nil }
        return max(0, e.metres - Int(((distanceKm - kmAuDepart) * 1000).rounded()))
    }

    mutating func demarrer(ecoule: Double, distanceKm: Double) {
        rang = 0
        debutDeLEtape = ecoule
        kmAuDepart = distanceKm
    }

    /// Un tour d'horloge : finit la course quand le GPS a couvert sa distance.
    /// Rend vrai quand une étape vient de se terminer (pour la voix et les vibrations).
    @discardableResult
    mutating func avancer(ecoule: Double, distanceKm: Double) -> Bool {
        guard let e = etapeEnCours, e.genre == .course else { return false }
        guard (distanceKm - kmAuDepart) * 1000 >= Double(e.metres) else { return false }
        finirLEtape(ecoule: ecoule, distanceKm: distanceKm)
        return true
    }

    /// « Kilomètre fait », touché : en salle, ou quand le GPS se trompe.
    mutating func finirLaCourse(ecoule: Double, distanceKm: Double) {
        guard etapeEnCours?.genre == .course else { return }
        finirLEtape(ecoule: ecoule, distanceKm: distanceKm)
    }

    /// « Je commence la station » : ferme la Roxzone.
    mutating func commencerLaStation(ecoule: Double, distanceKm: Double) {
        guard etapeEnCours?.genre == .roxzone else { return }
        finirLEtape(ecoule: ecoule, distanceKm: distanceKm)
    }

    /// « Aller suivant » sur un sled. Sans effet au-delà du dernier aller.
    mutating func allerSuivant() {
        guard let allers = etapeEnCours?.allers, allerEnCours < allers else { return }
        allerEnCours += 1
    }

    /// « Station finie » : la course suivante part aussitôt.
    mutating func finirLaStation(ecoule: Double, distanceKm: Double) {
        guard etapeEnCours?.genre == .station else { return }
        finirLEtape(ecoule: ecoule, distanceKm: distanceKm)
    }

    private mutating func finirLEtape(ecoule: Double, distanceKm: Double) {
        temps[rang] = secondesDeLEtape(a: ecoule)
        rang += 1
        debutDeLEtape = ecoule
        kmAuDepart = distanceKm
        allerEnCours = 1
    }

    /// Ce qui s'enregistre : toutes les étapes prévues, faites ou non. L'étape en cours à l'arrêt
    /// n'est pas faite.
    var releve: [TempsDEtape] {
        chrono.etapes.enumerated().map { i, e in
            TempsDEtape(genre: e.genre, station: e.station?.rawValue, libelle: e.libelle,
                        secondes: temps[i] ?? 0, cibleSecondes: e.cibleSecondes, faite: temps[i] != nil)
        }
    }
}

// MARK: - Le bilan

/// CE QU'UNE SÉANCE HYROX ENREGISTRÉE DIT.
///
/// La note suit l'esprit de `Realisation`, adaptée à des étapes qui ont un temps et non une allure :
/// chaque étape pèse sa cible, et rapporte sa cible multipliée par son efficacité (la cible sur le
/// temps réel, plafonnée à 1 : aller plus vite que la cible ne rapporte pas plus). Une étape pas
/// faite pèse sa cible et ne rapporte rien. Sans cible (séance à allure facile), pas de note.
struct BilanHyrox: Equatable {
    let etapes: [TempsDEtape]

    var totalSecondes: Int { etapes.filter(\.faite).map(\.secondes).reduce(0, +) }

    var note: Int? {
        let avecCible = etapes.filter { ($0.cibleSecondes ?? 0) > 0 }
        let poids = avecCible.compactMap(\.cibleSecondes).reduce(0, +)
        guard poids > 0 else { return nil }
        let rapporte = avecCible.filter(\.faite).reduce(0.0) { somme, e in
            let cible = Double(e.cibleSecondes ?? 0)
            return somme + cible * min(1, cible / Double(max(1, e.secondes)))
        }
        return Int((rapporte * 100 / Double(poids)).rounded())
    }

    var niveau: Realisation.Niveau? { note.map(Realisation.niveau(note:)) }

    /// L'écart cumulé des passages en Roxzone faits, en secondes.
    var ecartDeRoxzone: Int { etapes.filter { $0.genre == .roxzone }.compactMap(\.ecart).reduce(0, +) }
    var cibleDeRoxzone: Int {
        etapes.filter { $0.genre == .roxzone && $0.faite }.compactMap(\.cibleSecondes).reduce(0, +)
    }
    var ecartDeCourse: Int { etapes.filter { $0.genre == .course }.compactMap(\.ecart).reduce(0, +) }

    /// LES LIGNES DU TABLEAU D'ARRIVÉE : chaque course et chaque station, dans l'ordre, puis la
    /// Roxzone en une seule ligne (ses passages, un par un, seraient du bruit). Le temps d'une étape
    /// pas faite est nil.
    struct Ligne: Equatable {
        let libelle: String
        let secondes: Int?
        let ecart: Int?
    }

    var lignes: [Ligne] {
        var resultat = etapes.filter { $0.genre != .roxzone }.map { e in
            Ligne(libelle: e.libelle, secondes: e.faite ? e.secondes : nil, ecart: e.ecart)
        }
        let roxzone = etapes.filter { $0.genre == .roxzone && $0.faite }
        if !roxzone.isEmpty {
            let avecCible = roxzone.contains { $0.cibleSecondes != nil }
            resultat.append(Ligne(libelle: String(localized: "Roxzone"),
                                  secondes: roxzone.map(\.secondes).reduce(0, +),
                                  ecart: avecCible ? ecartDeRoxzone : nil))
        }
        return resultat
    }

    /// « +0:16 », « −0:08 » : un écart lisible, signe compris.
    static func ecartLisible(_ secondes: Int) -> String {
        let signe = secondes > 0 ? "+" : (secondes < 0 ? "\u{2212}" : "")
        return signe + TimeFormat.horloge(Double(abs(secondes)))
    }

    /// Le seuil sous lequel une perte n'en est pas une : dix secondes, le bruit d'un toucher.
    static let perteMinimale = 10

    enum Perte: Equatable {
        case transitions(Int)
        case course(Int)
        case station(String, Int)
    }

    /// Là où la séance a coûté le plus de temps par rapport aux cibles. Nil quand rien ne dépasse.
    var plusGrossePerte: Perte? {
        var candidats: [Perte] = [.transitions(ecartDeRoxzone), .course(ecartDeCourse)]
        for e in etapes where e.genre == .station {
            if let ecart = e.ecart { candidats.append(.station(e.libelle, ecart)) }
        }
        func secondes(_ p: Perte) -> Int {
            switch p {
            case .transitions(let s), .course(let s), .station(_, let s): return s
            }
        }
        guard let pire = candidats.max(by: { secondes($0) < secondes($1) }),
              secondes(pire) >= Self.perteMinimale else { return nil }
        return pire
    }

    /// La station la plus en retard, en proportion de sa cible : celle que le plan renforcera.
    /// Il faut 15 % et 15 s de retard au moins : en dessous, c'est le bruit d'un jour.
    var stationEnRetard: ProgrammeHyrox.Station? {
        let retards = etapes.compactMap { e -> (ProgrammeHyrox.Station, Double)? in
            guard e.genre == .station, let ecart = e.ecart, let cible = e.cibleSecondes, cible > 0,
                  ecart >= 15, let rang = e.station, let station = ProgrammeHyrox.Station(rawValue: rang)
            else { return nil }
            let relatif = Double(ecart) / Double(cible)
            return relatif >= 0.15 ? (station, relatif) : nil
        }
        return retards.max(by: { $0.1 < $1.1 })?.0
    }

    /// Les transitions ont-elles dérapé ? 30 s de retard cumulé au moins, et la moitié de leur cible.
    var transitionsADerape: Bool {
        ecartDeRoxzone >= 30 && Double(ecartDeRoxzone) >= 0.5 * Double(max(1, cibleDeRoxzone))
    }
}

// MARK: - Ce que le plan en fait

/// CE QUE LA DERNIÈRE SÉANCE HYROX CHANGE À LA SEMAINE SUIVANTE (28 décembre 2026).
///
/// Posé sur le profil à l'enregistrement d'une séance suivie au chrono (`AppState.endLiveRun`), lu
/// par le générateur pour les semaines qui suivent, et pas au-delà : une séance d'il y a deux mois ne
/// décide plus de rien. Deux effets, et la carte d'arrivée ne promet que ceux-là :
/// - des transitions qui ont dérapé : la course compromise de la semaine SUIVANTE porte la consigne
///   de les chronométrer (`noteDesTransitions`, visible sur l'accueil). Chaque semaine du programme
///   a sa course compromise, la promesse tient toujours ;
/// - une station en retard : les circuits de stations des TROIS semaines suivantes l'incluent, même
///   quand leur rotation ne l'aurait pas fait (`ProgrammeHyrox.circuit(phase:palier:renforcer:)`).
///   Trois et non une : une semaine de décharge, ou une semaine qui ne garde qu'une séance dure, n'a
///   pas de circuit, et « ton prochain circuit » doit rester vrai.
/// Une nouvelle séance suivie au chrono remplace l'ajustement.
struct AjustementHyrox: Codable, Equatable {
    /// La semaine du programme où la séance a été faite.
    var semaine: Int
    var transitions: Bool
    /// `ProgrammeHyrox.Station.rawValue`.
    var stationARenforcer: Int?

    init(semaine: Int, transitions: Bool, stationARenforcer: Int?) {
        self.semaine = semaine
        self.transitions = transitions
        self.stationARenforcer = stationARenforcer
    }

    /// Rien que des `decodeIfPresent` : enregistré sur le profil (voir `Session.swift`).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        semaine = try c.decodeIfPresent(Int.self, forKey: .semaine) ?? 0
        transitions = try c.decodeIfPresent(Bool.self, forKey: .transitions) ?? false
        stationARenforcer = try c.decodeIfPresent(Int.self, forKey: .stationARenforcer)
    }

    private enum CodingKeys: String, CodingKey { case semaine, transitions, stationARenforcer }

    static func depuis(_ bilan: BilanHyrox, semaine: Int) -> AjustementHyrox {
        AjustementHyrox(semaine: semaine, transitions: bilan.transitionsADerape,
                        stationARenforcer: bilan.stationEnRetard?.rawValue)
    }

    /// Les semaines où la station en retard est ajoutée aux circuits, après celle de la séance.
    static let semainesDeLaStation = 3

    /// La consigne des transitions vaut-elle pour la semaine `semaine` du programme ?
    func transitionsPour(semaine s: Int) -> Bool { transitions && s == semaine + 1 }

    /// La station à inclure dans les circuits de la semaine `semaine` du programme, ou nil.
    func stationPour(semaine s: Int) -> ProgrammeHyrox.Station? {
        guard s > semaine, s <= semaine + Self.semainesDeLaStation else { return nil }
        return station
    }

    var station: ProgrammeHyrox.Station? { stationARenforcer.flatMap(ProgrammeHyrox.Station.init(rawValue:)) }

    /// Des clés FIXES du catalogue : `adaptationNote` s'enregistre en français et se traduit à
    /// l'affichage (`AccueilView`).
    static let noteDesTransitions = "transitions chronométrées : ta Roxzone a coûté le plus la semaine dernière, file à la station sans t'arrêter"
    static let noteDeLaStation = "ta station la plus en retard la semaine dernière est ajoutée au circuit"
}
