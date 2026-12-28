import Foundation

// MARK: - LES MEILLEURS EFFORTS (28 décembre 2026)
//
// Le temps le plus court couru sur 1 km, 5 km, 10 km, un semi et un marathon, À L'INTÉRIEUR d'une
// sortie : un 10 km couru en 47 minutes contient un 5 km, et ce 5 km peut être le meilleur de
// l'année même si la sortie entière n'est le record de rien.
//
// Strava le fait depuis longtemps, et l'a étendu en avril 2026 aux meilleurs efforts de CHAQUE
// année, réservés à son abonnement pour la comparaison entre années. Ici, tout est gratuit, et les
// efforts nourrissent aussi les temps possibles (voir `PredictionDeTemps`).
//
// # TROIS SOURCES, DE LA PLUS FIDÈLE À LA PLUS APPROCHÉE
//
// 1. **Le tracé horodaté** (sorties GPS du téléphone depuis le 20 décembre 2026). Une fenêtre
//    glissante sur les distances cumulées : pour chaque point d'arrivée, le départ exact est
//    interpolé entre les deux points qui encadrent « arrivée moins la distance ». C'est la seule
//    source qui trouve un 5 km parti au kilomètre 2,37.
// 2. **Les temps au kilomètre** (`splits`). Une fenêtre de kilomètres ENTIERS consécutifs : elle
//    ne voit que les 5 km qui commencent sur une borne, donc elle ne fait jamais mieux que le tracé.
//    Elle ne sert que pour 1, 5 et 10 km — au-delà, il faudrait inventer le morceau de kilomètre
//    qui dépasse.
// 3. **La sortie entière**, quand sa distance tombe juste au-dessus d'une distance d'effort (de
//    la distance à 5 % de plus) : un 10,3 km en 50 min compte pour un 10 km en 48:32. C'est la
//    seule source pour une sortie de la montre ou de Santé, qui n'a ni tracé ni temps au km.
//
// Chaque distance prend la PREMIÈRE source qui a une réponse, dans cet ordre : une source plus
// fidèle n'est jamais remplacée par une approximation plus flatteuse.
//
// # CE QUI EST ÉCARTÉ
//
// - **Tout ce qui n'est pas de la course sur route** : le trail ne se compare pas au plat, le vélo
//   encore moins (même règle que les records de `StatsView`).
// - **Un effort plus rapide que 2:34/km** (6,5 m/s). Le record du monde du 1 000 m est à 2:11,
//   mais un saut de GPS sous un pont produit facilement un « kilomètre » en 1:50 ; et une personne
//   qui court réellement sous 2:34/km n'a pas besoin de cette app pour le savoir.

/// Les cinq distances suivies.
enum DistanceDEffort: String, CaseIterable, Codable, Identifiable {
    case unKm, cinqKm, dixKm, semi, marathon

    var id: String { rawValue }

    var metres: Double {
        switch self {
        case .unKm: return 1_000
        case .cinqKm: return 5_000
        case .dixKm: return 10_000
        case .semi: return 21_097.5
        case .marathon: return 42_195
        }
    }

    var km: Double { metres / 1_000 }

    var libelle: String {
        switch self {
        case .unKm: return String(localized: "1 km")
        case .cinqKm: return String(localized: "5 km")
        case .dixKm: return String(localized: "10 km")
        case .semi: return String(localized: "Semi-marathon")
        case .marathon: return String(localized: "Marathon")
        }
    }

    /// Les distances que les temps au kilomètre savent mesurer sans rien inventer.
    var kilometresEntiers: Int? {
        switch self {
        case .unKm: return 1
        case .cinqKm: return 5
        case .dixKm: return 10
        case .semi, .marathon: return nil
        }
    }
}

/// Les meilleurs efforts d'UNE sortie, enregistrés avec elle.
///
/// `version` permet de tout recalculer si la règle change : un relevé d'une version antérieure est
/// traité comme jamais calculé (voir `RunRecord.effortsAJour`).
struct EffortsDeLaSortie: Codable, Equatable {
    static let versionCourante = 1

    var version: Int
    /// Deux listes parallèles plutôt qu'un dictionnaire : SwiftData enregistre ce type comme un
    /// attribut composé, et des tableaux de valeurs simples y sont sûrs (comme `splits`), là où un
    /// dictionnaire ne l'est pas. `distances[i]` est un `DistanceDEffort.rawValue`, `temps[i]` ses
    /// secondes. Une distance absente n'a pas été courue, ou pas mesurée de façon fiable.
    var distances: [String]
    var temps: [Double]

    init(version: Int = EffortsDeLaSortie.versionCourante, distances: [String] = [], temps: [Double] = []) {
        self.version = version
        self.distances = distances
        self.temps = temps
    }

    init(_ parDistance: [DistanceDEffort: Double]) {
        let presentes = DistanceDEffort.allCases.filter { parDistance[$0] != nil }
        self.init(distances: presentes.map(\.rawValue), temps: presentes.compactMap { parDistance[$0] })
    }

    subscript(_ distance: DistanceDEffort) -> Double? {
        guard let i = distances.firstIndex(of: distance.rawValue), i < temps.count else { return nil }
        return temps[i]
    }

    var estVide: Bool { distances.isEmpty || temps.isEmpty }

    /// Rien que des `decodeIfPresent` : ces efforts sont ENREGISTRÉS avec la sortie, et le
    /// décodeur de SwiftData arrête le processus sur un `decode` dont la clé manque (voir
    /// `Session.swift`). Une version absente vaut 0 : elle sera recalculée.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 0
        distances = try c.decodeIfPresent([String].self, forKey: .distances) ?? []
        temps = try c.decodeIfPresent([Double].self, forKey: .temps) ?? []
    }

    private enum CodingKeys: String, CodingKey { case version, distances, temps }
}

enum MeilleursEfforts {
    /// 2:34/km. Voir l'en-tête.
    static let vitesseMaximalePlausible: Double = 6.5
    /// Une sortie entière compte pour une distance d'effort jusqu'à 5 % au-delà.
    static let margeDeLaSortieEntiere: Double = 1.05
    /// Le tracé n'est retenu que si sa longueur s'accorde avec la distance enregistrée, à 20 %
    /// près ; il est alors remis à l'échelle de celle-ci. Au-delà, il est trop bruité pour qu'on
    /// y cherche des secondes.
    static let ecartTolereDuTrace: ClosedRange<Double> = 0.8...1.25
    /// Un tronçon franchi à plus de 12 m/s (43 km/h) à pied est un saut de GPS : le tracé entier
    /// devient suspect, et ce sont les autres sources qui répondent. Les tronçons de moins de
    /// 20 m sont ignorés, deux points presque confondus donnant n'importe quelle vitesse.
    static let vitesseDeSautDeGPS: Double = 12
    static let tronconMinimalPourUnSaut: Double = 20

    // MARK: Le calcul pour une sortie

    static func calculer(route: [RunRecord.RoutePoint], splits: [String],
                         distanceKm: Double, durationSeconds: Int) -> EffortsDeLaSortie {
        let parTrace = dansLeTrace(route, distanceKm: distanceKm)
        let parTemps = dansLesTempsAuKm(splits.compactMap(PaceModel.parseSecPerKm),
                                        tousLisibles: splits.allSatisfy { PaceModel.parseSecPerKm($0) != nil })
        let parSortie = surLaSortieEntiere(distanceKm: distanceKm, durationSeconds: durationSeconds)
        var resultat: [DistanceDEffort: Double] = [:]
        for distance in DistanceDEffort.allCases {
            if let s = parTrace[distance] ?? parTemps[distance] ?? parSortie[distance] {
                resultat[distance] = s
            }
        }
        return EffortsDeLaSortie(resultat)
    }

    /// La fenêtre glissante sur le tracé horodaté. Voir l'en-tête, source 1.
    static func dansLeTrace(_ route: [RunRecord.RoutePoint], distanceKm: Double) -> [DistanceDEffort: Double] {
        // Seulement les points qui portent leur heure : un tracé d'avant le 20 décembre n'en a
        // aucun, et un tracé mêlé se lit sur ses seuls points datés.
        let dates = route.filter { $0.time != nil }
        let heures = dates.compactMap(\.time)
        guard heures.count >= 2, let origine = heures.first else { return [:] }
        let temps = heures.map { $0.timeIntervalSince(origine) }
        var cumul = RunVideoTimeline.distancesCumulees(dates)
        guard let longueur = cumul.last, longueur > 0 else { return [:] }
        for k in 1..<cumul.count {
            let troncon = cumul[k] - cumul[k - 1]
            let duree = temps[k] - temps[k - 1]
            guard troncon >= tronconMinimalPourUnSaut else { continue }
            if duree <= 0 || troncon / duree > vitesseDeSautDeGPS { return [:] }
        }
        let enregistree = distanceKm * 1_000
        if enregistree > 0 {
            let rapport = enregistree / longueur
            guard ecartTolereDuTrace.contains(rapport) else { return [:] }
            cumul = cumul.map { $0 * rapport }
        }
        var resultat: [DistanceDEffort: Double] = [:]
        for distance in DistanceDEffort.allCases {
            if let s = plusCourt(sur: distance.metres, cumul: cumul, temps: temps) {
                resultat[distance] = s
            }
        }
        return resultat
    }

    /// Le temps le plus court pour couvrir `metres`, départ interpolé. Nil si la sortie est plus
    /// courte, ou si tout ce qui la couvre est trop rapide pour être vrai.
    static func plusCourt(sur metres: Double, cumul: [Double], temps: [Double]) -> Double? {
        let n = cumul.count
        guard n == temps.count, n >= 2, let total = cumul.last, total >= metres else { return nil }
        var meilleur: Double?
        var i = 0
        for j in 1..<n {
            // Le départ le plus tardif qui laisse encore `metres` à couvrir jusqu'à j.
            while i + 1 < j && cumul[j] - cumul[i + 1] >= metres { i += 1 }
            guard cumul[j] - cumul[i] >= metres else { continue }
            let depart = cumul[j] - metres
            let troncon = cumul[i + 1] - cumul[i]
            let part = troncon > 0 ? (depart - cumul[i]) / troncon : 0
            let heureDeDepart = temps[i] + part * (temps[i + 1] - temps[i])
            let duree = temps[j] - heureDeDepart
            guard duree > 0, metres / duree <= vitesseMaximalePlausible else { continue }
            if meilleur.map({ duree < $0 }) ?? true { meilleur = duree }
        }
        return meilleur
    }

    /// Les kilomètres entiers consécutifs. Voir l'en-tête, source 2. Un seul temps illisible et
    /// la source entière est écartée : une fenêtre qui sauterait un kilomètre mesurerait 4 km.
    static func dansLesTempsAuKm(_ secondesParKm: [Double], tousLisibles: Bool = true) -> [DistanceDEffort: Double] {
        guard tousLisibles, !secondesParKm.isEmpty, secondesParKm.allSatisfy({ $0 > 0 }) else { return [:] }
        var resultat: [DistanceDEffort: Double] = [:]
        for distance in DistanceDEffort.allCases {
            guard let k = distance.kilometresEntiers, secondesParKm.count >= k else { continue }
            // Seules les fenêtres plausibles concourent : un kilomètre aberrant (saut de GPS)
            // écarte les fenêtres qui le contiennent, pas la distance entière. Même règle que
            // `plusCourt` sur le tracé.
            var fenetre = secondesParKm.prefix(k).reduce(0, +)
            var meilleur: Double?
            func retenir(_ f: Double) {
                guard distance.metres / f <= vitesseMaximalePlausible else { return }
                if meilleur.map({ f < $0 }) ?? true { meilleur = f }
            }
            retenir(fenetre)
            for fin in k..<secondesParKm.count {
                fenetre += secondesParKm[fin] - secondesParKm[fin - k]
                retenir(fenetre)
            }
            if let meilleur { resultat[distance] = meilleur }
        }
        return resultat
    }

    /// La sortie entière ramenée à la distance d'effort. Voir l'en-tête, source 3.
    static func surLaSortieEntiere(distanceKm: Double, durationSeconds: Int) -> [DistanceDEffort: Double] {
        let metres = distanceKm * 1_000
        guard metres > 0, durationSeconds > 0 else { return [:] }
        var resultat: [DistanceDEffort: Double] = [:]
        for distance in DistanceDEffort.allCases
        where metres >= distance.metres && metres <= distance.metres * margeDeLaSortieEntiere {
            let secondes = Double(durationSeconds) * distance.metres / metres
            guard distance.metres / secondes <= vitesseMaximalePlausible else { continue }
            resultat[distance] = secondes
        }
        return resultat
    }

    // MARK: Les records

    struct Record: Equatable {
        let distance: DistanceDEffort
        let secondes: Double
        let date: Date
    }

    /// Le meilleur effort de chaque distance parmi `sorties`. À égalité, le plus ancien garde le
    /// record : c'est lui qui l'a posé.
    static func records(_ sorties: [(date: Date, efforts: EffortsDeLaSortie)]) -> [DistanceDEffort: Record] {
        var resultat: [DistanceDEffort: Record] = [:]
        for sortie in sorties.sorted(by: { $0.date < $1.date }) {
            for distance in DistanceDEffort.allCases {
                guard let s = sortie.efforts[distance] else { continue }
                if resultat[distance].map({ s < $0.secondes }) ?? true {
                    resultat[distance] = Record(distance: distance, secondes: s, date: sortie.date)
                }
            }
        }
        return resultat
    }

    /// Les records de chaque année civile, la plus récente d'abord.
    static func parAnnee(_ sorties: [(date: Date, efforts: EffortsDeLaSortie)],
                         calendrier: Calendar = .current) -> [(annee: Int, records: [DistanceDEffort: Record])] {
        let groupes = Dictionary(grouping: sorties) { calendrier.component(.year, from: $0.date) }
        return groupes.keys.sorted(by: >).compactMap { annee in
            let r = records(groupes[annee] ?? [])
            return r.isEmpty ? nil : (annee: annee, records: r)
        }
    }

    /// Ce qu'une sortie vient de battre, distance par distance.
    enum Exploit: Equatable {
        /// Plus rapide que tout ce qui a été couru avant sur cette distance.
        case record
        /// Plus rapide que tout ce qui a été couru cette année, sans battre le record.
        case meilleurDeLAnnee
    }

    /// Les exploits de `sortie` face aux sorties ANTÉRIEURES. Un premier effort sur une distance
    /// n'est l'exploit de rien : il n'y avait rien à battre (même règle que les records de
    /// `RunRecord.beatsPersonalRecord`). Une sortie postérieure ne compte pas : relue dans six
    /// mois, une sortie qui était un record le reste.
    static func exploits(de sortie: (date: Date, efforts: EffortsDeLaSortie),
                         parmi autres: [(date: Date, efforts: EffortsDeLaSortie)],
                         calendrier: Calendar = .current) -> [DistanceDEffort: Exploit] {
        let avant = autres.filter { $0.date < sortie.date }
        let annee = calendrier.component(.year, from: sortie.date)
        var resultat: [DistanceDEffort: Exploit] = [:]
        for distance in DistanceDEffort.allCases {
            guard let s = sortie.efforts[distance] else { continue }
            let precedents = avant.compactMap { $0.efforts[distance] }
            guard let meilleurAvant = precedents.min() else { continue }
            if s < meilleurAvant {
                resultat[distance] = .record
                continue
            }
            let deLAnnee = avant.filter { calendrier.component(.year, from: $0.date) == annee }
                .compactMap { $0.efforts[distance] }
            if let meilleurDeLAnnee = deLAnnee.min(), s < meilleurDeLAnnee {
                resultat[distance] = .meilleurDeLAnnee
            }
        }
        return resultat
    }
}

// MARK: - LES TEMPS POSSIBLES, DEPUIS LES MEILLEURS EFFORTS

/// La prédiction de `StatsView` partait de l'allure MOYENNE de la sortie la plus rapide parmi les
/// dix dernières. Un 12 km avec un 5 km rapide au milieu n'y valait que sa moyenne, et un 10 km de
/// course, couru à fond, ne pesait pas plus qu'un footing de la même allure.
///
/// Désormais : le VDOT de chaque meilleur effort des douze dernières semaines (5 km et plus —
/// un kilomètre rapide prédit un marathon que personne ne court), et le plus haut l'emporte.
/// C'est la façon dont Daniels lit une saison : la meilleure performance récente dit la forme.
enum PredictionDeTemps {
    static let fenetreEnJours = 84
    /// L'évolution se lit sur quatre semaines : la prédiction d'aujourd'hui face à celle qu'on
    /// aurait faite il y a 28 jours, avec les efforts connus à ce moment-là.
    static let reculEnJours = 28
    static let distancesRetenues: [DistanceDEffort] = [.cinqKm, .dixKm, .semi, .marathon]

    struct Forme: Equatable {
        let vdot: Double
        let source: DistanceDEffort
        let date: Date
    }

    /// La forme au jour `au` : le meilleur VDOT des efforts des 84 jours qui précèdent.
    static func forme(_ sorties: [(date: Date, efforts: EffortsDeLaSortie)], au: Date) -> Forme? {
        let debut = au.addingTimeInterval(-Double(fenetreEnJours) * 86_400)
        var meilleure: Forme?
        for sortie in sorties where sortie.date > debut && sortie.date <= au {
            for distance in distancesRetenues {
                guard let s = sortie.efforts[distance],
                      let vdot = Vdot.depuisPerformanceBrut(km: distance.km, secondes: s),
                      vdot >= Vdot.vdotMin, vdot <= Vdot.vdotMax else { continue }
                if meilleure.map({ vdot > $0.vdot }) ?? true {
                    meilleure = Forme(vdot: vdot, source: distance, date: sortie.date)
                }
            }
        }
        return meilleure
    }

    static func secondes(_ forme: Forme, km: Double) -> Double {
        Vdot.allureDeCourse(vdot: forme.vdot, km: km) * km
    }

    /// De combien la prédiction sur `km` a bougé en quatre semaines, en secondes : négatif quand
    /// elle a baissé (on va plus vite). Nil sans forme connue à l'une des deux dates, ou quand la
    /// forme n'a pas changé — « 0 s » n'est pas une nouvelle.
    static func evolution(_ sorties: [(date: Date, efforts: EffortsDeLaSortie)], km: Double, au: Date) -> Double? {
        guard let maintenant = forme(sorties, au: au),
              let avant = forme(sorties, au: au.addingTimeInterval(-Double(reculEnJours) * 86_400))
        else { return nil }
        let ecart = secondes(maintenant, km: km) - secondes(avant, km: km)
        return abs(ecart) < 1 ? nil : ecart
    }
}

// MARK: - Sur le relevé

extension RunRecord {
    /// Les efforts de cette sortie, calculés une fois puis gardés. Nil hors course sur route.
    ///
    /// MODIFIE LE RELEVÉ : à appeler hors du `body` d'une vue (au lancement, dans un `.task` ou un
    /// `.onAppear`), jamais pendant le dessin.
    @discardableResult
    func effortsAJour() -> EffortsDeLaSortie? {
        guard discipline == .run else { return nil }
        if let efforts, efforts.version == EffortsDeLaSortie.versionCourante { return efforts }
        let calcules = MeilleursEfforts.calculer(route: route, splits: splits,
                                                 distanceKm: distanceKm, durationSeconds: durationSeconds)
        efforts = calcules
        return calcules
    }

    /// Les efforts déjà calculés, sans rien écrire : ce qu'une vue peut lire pendant son dessin.
    var effortsConnus: EffortsDeLaSortie? {
        guard discipline == .run, let efforts, efforts.version == EffortsDeLaSortie.versionCourante,
              !efforts.estVide else { return nil }
        return efforts
    }
}

extension Array where Element == RunRecord {
    /// Les sorties dont les efforts sont connus, prêtes pour `MeilleursEfforts` et `PredictionDeTemps`.
    var avecEfforts: [(date: Date, efforts: EffortsDeLaSortie)] {
        compactMap { run in run.effortsConnus.map { (date: run.date, efforts: $0) } }
    }
}
