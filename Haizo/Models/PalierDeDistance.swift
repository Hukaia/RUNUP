import Foundation

/// LES PALIERS DE DISTANCE (chantier C du plan pratique, 11 décembre 2026).
///
/// Le premier 5 km, le premier 10 km, le premier semi, le premier marathon : quatre moments où
/// une coureuse se dit « je peux ». L'app les laissait passer sous le seul « Nouveau record
/// personnel », et rien ne menait de là vers une course. Charlotte : « que ça leur donne envie de
/// faire des courses par la suite ».
///
/// À la fin d'une sortie à pied (route ou trail) qui atteint une de ces distances pour la PREMIÈRE
/// fois, l'écran de fin de sortie le dit ; et à qui ne prépare encore aucune course (objectif sans
/// date), il propose trois vraies courses de la distance SUIVANTE, avec le temps de s'y préparer.
/// Le marathon n'a pas de suite : l'ultra est un autre sport, on ne le pousse à personne.
enum PalierDeDistance: Int, CaseIterable, Comparable {
    case cinq, dix, semi, marathon

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    /// La distance officielle.
    var km: Double {
        switch self {
        case .cinq: return 5
        case .dix: return 10
        case .semi: return 21.0975
        case .marathon: return 42.195
        }
    }

    /// Le GPS rogne une distance réelle d'un ou deux pour cent : un 5 km couru d'un bout à
    /// l'autre s'affiche parfois 4,93. On accepte deux pour cent de moins, jamais davantage.
    static let toleranceDuGPS = 0.98

    /// À partir de combien de kilomètres mesurés la sortie franchit le palier.
    var seuil: Double { km * Self.toleranceDuGPS }

    var suivant: PalierDeDistance? { PalierDeDistance(rawValue: rawValue + 1) }

    /// La catégorie du calendrier qui correspond, celle du filtre de distance et du serveur.
    var filtre: FiltreDeDistance {
        switch self {
        case .cinq: return .cinq
        case .dix: return .dix
        case .semi: return .semi
        case .marathon: return .marathon
        }
    }

    /// La valeur envoyée à la mesure (`milestone_reached`), dans une liste fermée.
    var mesure: String { filtre.rawValue }

    var felicitation: String {
        switch self {
        case .cinq: return String(localized: "Ton premier 5 km !")
        case .dix: return String(localized: "Ton premier 10 km !")
        case .semi: return String(localized: "Ton premier semi-marathon !")
        case .marathon: return String(localized: "Ton premier marathon !")
        }
    }

    /// Le titre de la fête, en très grand (voir `HZFete`) : court, il tient sur deux lignes.
    var titreCourt: String {
        switch self {
        case .cinq: return String(localized: "Premier 5 km")
        case .dix: return String(localized: "Premier 10 km")
        case .semi: return String(localized: "Premier semi")
        case .marathon: return String(localized: "Premier marathon")
        }
    }

    /// La ligne sous le titre de la fête : la marche d'après, ou rien après le marathon.
    var marcheSuivante: String? {
        switch suivant {
        case .dix?: return String(localized: "La marche suivante : un 10 km.")
        case .semi?: return String(localized: "La marche suivante : un semi-marathon.")
        case .marathon?: return String(localized: "La marche suivante : un marathon.")
        case .cinq?, nil: return nil
        }
    }

    // MARK: Fêté une fois par sortie

    static let cleDeLaFete = "haizo.fete.derniereSortie"

    static func doitFeter(_ sortie: Date, _ defaults: UserDefaults = .standard) -> Bool {
        defaults.double(forKey: cleDeLaFete) != sortie.timeIntervalSince1970
    }

    static func noterLaFete(_ sortie: Date, _ defaults: UserDefaults = .standard) {
        defaults.set(sortie.timeIntervalSince1970, forKey: cleDeLaFete)
    }

    /// Ce qui suit la félicitation : la marche d'après, ou, après le marathon, rien à gravir.
    var phraseDeLaSuite: String {
        switch suivant {
        case .dix?: return String(localized: "La marche suivante : un 10 km. En voici trois, avec le temps de t'y préparer.")
        case .semi?: return String(localized: "La marche suivante : un semi-marathon. En voici trois, avec le temps de t'y préparer.")
        case .marathon?: return String(localized: "La marche suivante : un marathon. En voici trois, avec le temps de t'y préparer.")
        case .cinq?, nil: return String(localized: "42,195 km. Celui-là, tu le garderas.")
        }
    }

    /// Le temps de préparation qu'on laisse avant la course proposée, selon sa distance : assez
    /// pour s'y préparer sans se blesser, pas si loin qu'on n'y croie plus. Un marathon demande
    /// seize semaines au moins après un premier semi.
    var semainesDePreparation: ClosedRange<Int> {
        switch self {
        case .cinq: return 4...12
        case .dix: return 6...16
        case .semi: return 8...20
        case .marathon: return 16...28
        }
    }

    static let combien = 3

    // MARK: Le palier franchi

    /// Le palier que `distance` franchit pour la première fois, quand la plus longue sortie
    /// d'avant valait `meilleureAvant`. Le plus haut s'il en franchit plusieurs d'un coup (un
    /// premier semi sans 10 km avant lui reste un premier semi). nil sinon.
    static func franchi(par distance: Double, meilleureAvant: Double) -> PalierDeDistance? {
        guard distance.isFinite, meilleureAvant.isFinite else { return nil }
        return allCases.filter { distance >= $0.seuil && meilleureAvant < $0.seuil }.max()
    }

    /// Le palier franchi par cette sortie, comparée aux sorties à pied d'AVANT elle. Le vélo et la
    /// natation n'en ont pas : quarante kilomètres à vélo ne sont pas un premier marathon.
    static func franchi(par sortie: RunRecord, parmi toutes: [RunRecord]) -> PalierDeDistance? {
        guard sortie.discipline.wearsShoes else { return nil }
        let meilleureAvant = toutes.onFoot
            .filter { $0 !== sortie && $0.date < sortie.date }
            .map(\.distanceKm)
            .max() ?? 0
        return franchi(par: sortie.distanceKm, meilleureAvant: meilleureAvant)
    }

    // MARK: Les courses de la marche suivante

    /// Trois courses sur route de la distance suivante, dans la fenêtre de préparation, aux
    /// inscriptions ni closes ni complètes. Celles du pays de la coureuse d'abord (`pays`, la
    /// région de l'iPhone, ISO 3166), puis les plus proches dans le temps.
    static func coursesSuivantes(apres palier: PalierDeDistance, parmi courses: [RaceEvent], pays: String?,
                                 maintenant: Date = .now, calendrier: Calendar = .current) -> [RaceEvent] {
        guard let suite = palier.suivant,
              let debut = calendrier.date(byAdding: .day, value: suite.semainesDePreparation.lowerBound * 7, to: maintenant),
              let fin = calendrier.date(byAdding: .day, value: suite.semainesDePreparation.upperBound * 7, to: maintenant)
        else { return [] }
        let retenues = courses.filter { course in
            guard course.discipline == "run", let jour = course.jour, jour >= debut, jour <= fin else { return false }
            if let statut = course.registrationStatus, statut == "complete" || statut == "fermee" { return false }
            return course.formats.contains { FiltreDeDistance.categorie(de: $0) == suite.filtre }
        }
        func chezSoi(_ course: RaceEvent) -> Bool {
            guard let pays, let sien = course.country else { return false }
            return sien.caseInsensitiveCompare(pays) == .orderedSame
        }
        return Array(retenues.sorted { a, b in
            if chezSoi(a) != chezSoi(b) { return chezSoi(a) }
            return (a.jour ?? .distantFuture) < (b.jour ?? .distantFuture)
        }.prefix(combien))
    }

    /// Le format de la course qui correspond à la marche suivante, pour la tuile (« 21,1 km »).
    static func formatDeLaSuite(_ course: RaceEvent, apres palier: PalierDeDistance) -> Double? {
        guard let suite = palier.suivant else { return nil }
        return course.formats.first { FiltreDeDistance.categorie(de: $0) == suite.filtre }
    }
}

extension PalierDeDistance {
    // MARK: Une mesure par sortie
    //
    // L'écran de fin de sortie réapparaît (ressenti donné, retour d'une page de course) : la
    // mesure `milestone_reached` ne doit partir qu'une fois pour une même sortie.

    static let cleDeLaMesure = "haizo.palier.derniereSortieMesuree"

    static func doitMesurer(_ sortie: Date, _ defaults: UserDefaults = .standard) -> Bool {
        defaults.double(forKey: cleDeLaMesure) != sortie.timeIntervalSince1970
    }

    static func noterLaMesure(_ sortie: Date, _ defaults: UserDefaults = .standard) {
        defaults.set(sortie.timeIntervalSince1970, forKey: cleDeLaMesure)
    }
}
