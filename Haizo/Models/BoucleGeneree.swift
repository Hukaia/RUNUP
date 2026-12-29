import Foundation

/// LA BOUCLE GÉNÉRÉE (28 décembre 2026) : la géométrie, sans réseau.
///
/// Strava propose des itinéraires générés depuis un point de départ, pour ses abonnés. Ici : une
/// distance choisie, et une boucle qui part et revient au même endroit, en suivant les rues à pied
/// (les itinéraires piétons d'Apple Plans, voir `GenerateurDeBoucle`).
///
/// # LE TRIANGLE
///
/// La boucle passe par deux points qui forment, avec le départ, un triangle équilatéral : côté
/// `r`, orienté selon un cap. À vol d'oiseau le tour fait `3 r` ; par les rues, environ 1,3 fois
/// plus (le facteur de détour mesuré en ville est de 1,2 à 1,4). D'où `r = distance / (3 × 1,3)`.
/// Le premier essai n'est presque jamais juste : le rayon est corrigé une fois, à proportion de
/// l'écart (`rayonCorrige`). Cinq caps séparés de 72° donnent cinq boucles différentes, pour
/// « Une autre ».
enum BoucleGeneree {
    static let facteurDesRues = 1.3
    static let caps: [Double] = [0, 72, 144, 216, 288]
    /// Une boucle à 15 % près de la distance demandée est acceptée telle quelle.
    static let tolerance = 0.15
    static let rayonTerrestre = 6_371_000.0

    /// Le côté du triangle, en mètres, pour une boucle de `distanceKm` par les rues.
    static func rayon(distanceKm: Double) -> Double {
        distanceKm * 1_000 / (3 * facteurDesRues)
    }

    /// Le rayon corrigé après un premier essai : la boucle obtenue est-elle trop longue, on
    /// rapproche les points ; trop courte, on les éloigne. Borné à un facteur deux dans chaque
    /// sens, pour qu'un itinéraire aberrant ne jette pas les points à l'autre bout de la ville.
    static func rayonCorrige(_ rayon: Double, obtenuKm: Double, cibleKm: Double) -> Double {
        guard obtenuKm > 0 else { return rayon }
        return rayon * min(2, max(0.5, cibleKm / obtenuKm))
    }

    static func estAcceptable(obtenuKm: Double, cibleKm: Double) -> Bool {
        cibleKm > 0 && abs(obtenuKm - cibleKm) / cibleKm <= tolerance
    }

    /// Le point à `metres` de `depart`, au cap donné (0 au nord, sens des aiguilles d'une montre).
    static func decaler(_ depart: (lat: Double, lng: Double), metres: Double, cap: Double) -> (lat: Double, lng: Double) {
        let d = metres / rayonTerrestre
        let c = cap * .pi / 180
        let p1 = depart.lat * .pi / 180, l1 = depart.lng * .pi / 180
        let p2 = asin(sin(p1) * cos(d) + cos(p1) * sin(d) * cos(c))
        let l2 = l1 + atan2(sin(c) * sin(d) * cos(p1), cos(d) - sin(p1) * sin(p2))
        return (lat: p2 * 180 / .pi, lng: l2 * 180 / .pi)
    }

    /// Les deux points de passage : au cap `cap`, puis 60° plus loin, tous deux à `rayon` du départ.
    static func pointsDePassage(depart: (lat: Double, lng: Double), rayon: Double,
                                cap: Double) -> [(lat: Double, lng: Double)] {
        [decaler(depart, metres: rayon, cap: cap), decaler(depart, metres: rayon, cap: cap + 60)]
    }
}

extension BoucleGeneree {
    /// Les distances proposées dans la feuille, en kilomètres.
    static let distancesProposees: [Double] = [5, 8, 10, 15]
    /// La plus courte et la plus longue, pour les phrases qui annoncent la feuille (« De 5 à 15 km »).
    static var plusCourteKm: Int { Int(distancesProposees.min() ?? distanceParDefaut) }
    static var plusLongueKm: Int { Int(distancesProposees.max() ?? distanceParDefaut) }

    /// LA FORME D'UNE BOUCLE, pour l'annoncer avant qu'elle soit tracée (la carte « Pour toi »
    /// d'Explorer). Une illustration, pas un calcul : un tour irrégulier, comme une boucle qui suit
    /// des rues, qui part et revient au même point. Le triangle des points de passage, dessiné seul,
    /// se lisait comme un bouton « lecture » (capture Refonte du 29 décembre).
    static var apercu: [(lat: Double, lng: Double)] {
        let tour = (0..<pointsDeLApercu).map { rang -> (lat: Double, lng: Double) in
            let angle = Double(rang) / Double(pointsDeLApercu) * 2 * .pi
            let rayon = 1 + ondulationLente * sin(3 * angle) + ondulationVive * cos(5 * angle)
            return (lat: rayon * sin(angle), lng: rayon * cos(angle))
        }
        // Le dernier point EST le premier : la boucle se referme exactement, sans arrondi de sinus.
        return tour + tour.prefix(1)
    }
    static let pointsDeLApercu = 36
    static let ondulationLente = 0.16
    static let ondulationVive = 0.07
    static let distanceParDefaut: Double = 8
}
