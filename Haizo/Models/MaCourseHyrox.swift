import Foundation

/// MA COURSE HYROX (28 décembre 2026) : les temps officiels d'une épreuve, saisis après coup, et ce
/// qu'ils disent.
///
/// # POURQUOI LA SAISIE, ET PAS UN IMPORT
///
/// Les temps officiels vivent sur le site de résultats de HYROX. Les aller chercher automatiquement
/// voudrait dire lire ce site, et HYROX aurait envoyé des mises en demeure à des sites de résultats en
/// octobre 2026 (rapporté par HYROX Insider, de seconde main). Elle les recopie donc : huit courses,
/// huit stations, la Roxzone, ce que la page de résultats affiche. Chaque champ est facultatif : une
/// analyse sur ce qu'elle a saisi vaut mieux qu'un formulaire qui refuse tout pour un temps oublié.
///
/// # À QUOI LES TEMPS SONT COMPARÉS
///
/// Aux cibles de `RepartitionHyrox`, à l'échelle de son objectif (ou à la médiane de sa division) :
/// - une course : le huitième du temps de course médian. Les médianes publiques des femmes ne donnent
///   que le total ; le découpage par course, qui ralentit au fil de l'épreuve, n'est pas inventé ;
/// - une station : la cible de la station entière (voir l'en-tête de `RepartitionHyrox`, et sa
///   limite pour les femmes) ;
/// - la Roxzone : la Roxzone médiane entière. Elle dépend beaucoup du lieu (de 4:37 à 13:56 selon les
///   épreuves, d'après StationZero) : un écart en Roxzone se lit avec ce recul.
struct ResultatHyrox: Codable, Equatable {
    var date: Date
    /// Les huit courses, en secondes, dans l'ordre. 0 : pas saisie.
    var courses: [Int]
    /// Les huit stations, en secondes, dans l'ordre de l'épreuve (`ProgrammeHyrox.Station.rawValue`).
    /// 0 : pas saisie.
    var stations: [Int]
    /// La Roxzone entière, en secondes. 0 : pas saisie.
    var roxzone: Int

    static let segments = ChargesHyrox.Format.segmentsDeCourse

    init(date: Date, courses: [Int], stations: [Int], roxzone: Int) {
        self.date = date
        self.courses = Self.huit(courses)
        self.stations = Self.huit(stations)
        self.roxzone = max(0, roxzone)
    }

    /// Rien que des `decodeIfPresent` : enregistré sur le profil (voir `Session.swift`).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? .distantPast
        courses = Self.huit(try c.decodeIfPresent([Int].self, forKey: .courses) ?? [])
        stations = Self.huit(try c.decodeIfPresent([Int].self, forKey: .stations) ?? [])
        roxzone = max(0, try c.decodeIfPresent(Int.self, forKey: .roxzone) ?? 0)
    }

    private enum CodingKeys: String, CodingKey { case date, courses, stations, roxzone }

    /// Huit valeurs exactement, jamais négatives : un relevé abîmé ne fait pas sortir d'un index.
    private static func huit(_ valeurs: [Int]) -> [Int] {
        (0..<segments).map { valeurs.indices.contains($0) ? max(0, valeurs[$0]) : 0 }
    }

    var estVide: Bool { courses.allSatisfy { $0 == 0 } && stations.allSatisfy { $0 == 0 } && roxzone == 0 }

    /// Le temps saisi, tout compris.
    var total: Int { courses.reduce(0, +) + stations.reduce(0, +) + roxzone }

    /// « 4:32 » ou « 1:04:32 » en secondes. Nil pour un champ vide ou illisible : des secondes à 60
    /// ou plus, des lettres, un nombre sans deux-points (« 432 » ne dit pas s'il s'agit de minutes).
    static func lire(_ texte: String) -> Int? {
        let propre = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !propre.isEmpty else { return nil }
        let bouts = propre.split(separator: ":", omittingEmptySubsequences: false).map { Int($0) }
        guard bouts.count == 2 || bouts.count == 3, bouts.allSatisfy({ $0 != nil }) else { return nil }
        let n = bouts.compactMap { $0 }
        guard n.allSatisfy({ $0 >= 0 }), n.dropFirst().allSatisfy({ $0 < 60 }) else { return nil }
        return n.count == 3 ? n[0] * 3600 + n[1] * 60 + n[2] : n[0] * 60 + n[1]
    }
}

/// CE QUE LES TEMPS D'UNE ÉPREUVE DISENT, face aux cibles.
struct AnalyseHyrox: Equatable {
    struct Ligne: Equatable {
        let libelle: String
        let secondes: Int
        let cible: Int
        var ecart: Int { secondes - cible }
    }

    struct Perte: Equatable {
        let libelle: String
        let secondes: Int
    }

    /// Les segments saisis, dans l'ordre de l'épreuve : course 1, station 1, course 2…, la Roxzone.
    let lignes: [Ligne]
    let total: Int
    /// Les trois plus grosses pertes, de la plus grosse à la plus petite ; dix secondes au moins.
    let pertes: [Perte]
    /// La station la plus en retard en proportion : 15 % et 15 s au moins. Le plan la renforcera.
    let stationEnRetard: ProgrammeHyrox.Station?
    /// La Roxzone a-t-elle coûté cher ? 30 s et 15 % de plus que sa cible au moins.
    let transitionsADerape: Bool

    static let perteMinimale = 10

    static func pour(_ r: ResultatHyrox, division: HyroxDivision?, objectifSecondes: Int?) -> AnalyseHyrox {
        let t = RepartitionHyrox.totaux(division)
        let facteur = RepartitionHyrox.facteur(division: division, objectifSecondes: objectifSecondes)
        let cibleDeCourse = Int((Double(t.courses) / Double(ResultatHyrox.segments) * facteur).rounded())
        let cibleDeRoxzone = Int((Double(t.roxzone) * facteur).rounded())

        var lignes: [Ligne] = []
        var retards: [(ProgrammeHyrox.Station, Double)] = []
        var candidats: [Perte] = []
        var ecartDeCourse = 0
        for i in 0..<ResultatHyrox.segments {
            if r.courses[i] > 0 {
                let l = Ligne(libelle: String(localized: "Course \(i + 1)"), secondes: r.courses[i], cible: cibleDeCourse)
                lignes.append(l)
                ecartDeCourse += l.ecart
            }
            if r.stations[i] > 0, let station = ProgrammeHyrox.Station(rawValue: i) {
                let cible = Int(RepartitionHyrox.cibleDeStation(station, division: division,
                                                                objectifSecondes: objectifSecondes).rounded())
                let l = Ligne(libelle: station.nom, secondes: r.stations[i], cible: cible)
                lignes.append(l)
                candidats.append(Perte(libelle: station.nom, secondes: l.ecart))
                if l.ecart >= 15, cible > 0, Double(l.ecart) / Double(cible) >= 0.15 {
                    retards.append((station, Double(l.ecart) / Double(cible)))
                }
            }
        }
        var transitions = false
        if r.roxzone > 0 {
            let l = Ligne(libelle: String(localized: "Roxzone"), secondes: r.roxzone, cible: cibleDeRoxzone)
            lignes.append(l)
            candidats.append(Perte(libelle: String(localized: "les transitions"), secondes: l.ecart))
            transitions = l.ecart >= 30 && Double(l.ecart) >= 0.15 * Double(max(1, cibleDeRoxzone))
        }
        if r.courses.contains(where: { $0 > 0 }) {
            candidats.append(Perte(libelle: String(localized: "la course"), secondes: ecartDeCourse))
        }
        let pertes = candidats
            .filter { $0.secondes >= perteMinimale }
            .sorted { $0.secondes > $1.secondes }
        return AnalyseHyrox(lignes: lignes, total: r.total, pertes: Array(pertes.prefix(3)),
                            stationEnRetard: retards.max(by: { $0.1 < $1.1 })?.0,
                            transitionsADerape: transitions)
    }

    /// Ce que le plan en fait, posé sur le profil comme après une séance suivie au chrono.
    func ajustement(semaine: Int) -> AjustementHyrox {
        AjustementHyrox(semaine: semaine, transitions: transitionsADerape,
                        stationARenforcer: stationEnRetard?.rawValue)
    }
}
