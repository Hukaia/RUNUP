import Foundation

// MARK: - SUIVRE UN ITINÉRAIRE EN COURANT (28 décembre 2026)
//
// Les itinéraires du Club se découvraient, s'enregistraient et se commentaient, mais pendant la
// course il n'en restait rien : « M'y rendre » ouvrait Plans jusqu'au départ, et ensuite il
// fallait connaître le parcours par cœur. Strava annonce pour ses abonnés un guidage vocal « tour
// par tour » ; celui-ci est gratuit, et il parle avec la voix du coach, déjà dans l'oreille.
//
// # CE QUE FAIT LE GUIDAGE
//
// - **Les virages** sont trouvés une fois, au départ : le tracé est rééchantillonné tous les 10 m,
//   le cap d'arrivée (30 m avant) et le cap de départ (30 m après) sont comparés en chaque point,
//   et un changement d'au moins 45° est un virage. Les points voisins d'un même virage n'en font
//   qu'un (le plus franc), et deux virages à moins de 40 m l'un de l'autre aussi.
// - **La progression** est la projection de la position sur le tracé, cherchée d'abord un peu en
//   arrière et loin en avant du dernier point connu : un parcours qui repasse par la même rue ne
//   fait pas sauter la coureuse au deuxième passage.
// - **Les annonces** : un virage est annoncé une fois, entre 120 et 30 m avant (« Dans 100 m, à
//   gauche ») ; au-delà de 60 m du tracé pendant dix secondes, « tu t'éloignes » ; revenue à moins
//   de 30 m, « te revoilà » ; à moins de 30 m de la fin, « fin du parcours ».

struct GuidageDItineraire {

    struct Point: Equatable {
        let lat: Double
        let lng: Double
    }

    struct Virage: Equatable {
        /// La distance du virage depuis le départ, le long du tracé.
        let aMetres: Double
        let aGauche: Bool
        let angle: Double
    }

    enum Annonce: Equatable {
        case virage(aGauche: Bool, dansMetres: Int)
        case horsParcours
        case deRetour
        case arrivee
    }

    static let pas: Double = 10
    static let demiFenetreDuCap = 3
    static let angleDUnVirage: Double = 45
    static let ecartEntreDeuxVirages: Double = 40
    static let annonceAuPlusTot: Double = 120
    static let annonceAuPlusTard: Double = 30
    static let distanceHorsParcours: Double = 60
    static let distanceSurLeParcours: Double = 30
    static let secondesAvantDeDireHorsParcours = 10
    static let distanceDArrivee: Double = 30
    static let longueurMinimale: Double = 200

    let points: [Point]
    let cumul: [Double]
    let virages: [Virage]
    var longueur: Double { cumul.last ?? 0 }

    private(set) var progression: Double = 0
    private(set) var indice = 0
    private(set) var horsParcours = false
    private var secondesLoin = 0
    private var viragesAnnonces = Set<Int>()
    private var arriveeAnnoncee = false

    var restant: Double { max(0, longueur - progression) }
    var restantKm: Double { restant / 1_000 }

    /// Nil pour un tracé trop court pour être suivi (moins de 200 m, ou moins de deux points).
    init?(coordonnees: [(lat: Double, lng: Double)]) {
        let bruts = coordonnees.map { Point(lat: $0.lat, lng: $0.lng) }
        guard bruts.count >= 2 else { return nil }
        let reechantillonnes = Self.reechantillonner(bruts, pas: Self.pas)
        guard reechantillonnes.count >= 2 else { return nil }
        var c: [Double] = [0]
        for i in 1..<reechantillonnes.count {
            c.append(c[i - 1] + Self.metres(reechantillonnes[i - 1], reechantillonnes[i]))
        }
        guard let total = c.last, total >= Self.longueurMinimale else { return nil }
        points = reechantillonnes
        cumul = c
        virages = Self.virages(reechantillonnes, cumul: c)
    }

    // MARK: La géométrie

    static let rayonTerrestre = 6_371_000.0

    static func metres(_ a: Point, _ b: Point) -> Double {
        let p1 = a.lat * .pi / 180, p2 = b.lat * .pi / 180
        let dp = (b.lat - a.lat) * .pi / 180, dl = (b.lng - a.lng) * .pi / 180
        let h = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
        return 2 * rayonTerrestre * atan2(sqrt(h), sqrt(max(0, 1 - h)))
    }

    /// Le cap de `a` vers `b`, en degrés, 0 au nord, dans le sens des aiguilles d'une montre.
    static func cap(_ a: Point, _ b: Point) -> Double {
        let p1 = a.lat * .pi / 180, p2 = b.lat * .pi / 180
        let dl = (b.lng - a.lng) * .pi / 180
        let y = sin(dl) * cos(p2)
        let x = cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl)
        let degres = atan2(y, x) * 180 / .pi
        return degres < 0 ? degres + 360 : degres
    }

    /// Un point tous les `pas` mètres le long du tracé, le dernier point compris.
    static func reechantillonner(_ trace: [Point], pas: Double) -> [Point] {
        guard let premier = trace.first else { return [] }
        var resultat = [premier]
        var reste = pas
        for i in 1..<trace.count {
            var a = trace[i - 1]
            let b = trace[i]
            var segment = metres(a, b)
            while segment >= reste, segment > 0 {
                let t = reste / segment
                let p = Point(lat: a.lat + (b.lat - a.lat) * t, lng: a.lng + (b.lng - a.lng) * t)
                resultat.append(p)
                a = p
                segment -= reste
                reste = pas
            }
            reste -= segment
        }
        // La fin est TOUJOURS la vraie arrivée : un dernier point à moins d'un demi-pas d'elle la
        // remplace, au-delà elle s'ajoute. Sans ça, jusqu'à 5 m de parcours disparaissaient.
        if let dernier = trace.last, let fin = resultat.last {
            if metres(fin, dernier) > pas / 2 {
                resultat.append(dernier)
            } else if resultat.count > 1 {
                resultat[resultat.count - 1] = dernier
            }
        }
        return resultat
    }

    static func virages(_ p: [Point], cumul: [Double]) -> [Virage] {
        let k = demiFenetreDuCap
        guard p.count > 2 * k else { return [] }
        var candidats: [(i: Int, delta: Double)] = []
        for i in k..<(p.count - k) {
            var delta = cap(p[i], p[i + k]) - cap(p[i - k], p[i])
            if delta > 180 { delta -= 360 }
            if delta <= -180 { delta += 360 }
            if abs(delta) >= angleDUnVirage { candidats.append((i, delta)) }
        }
        // Les points voisins d'un même virage n'en font qu'un : le plus franc.
        var groupes: [[(i: Int, delta: Double)]] = []
        for c in candidats {
            if let dernier = groupes.last?.last, c.i - dernier.i <= k { groupes[groupes.count - 1].append(c) }
            else { groupes.append([c]) }
        }
        var resultat: [Virage] = []
        for groupe in groupes {
            guard let franc = groupe.max(by: { abs($0.delta) < abs($1.delta) }) else { continue }
            let virage = Virage(aMetres: cumul[franc.i], aGauche: franc.delta < 0, angle: abs(franc.delta))
            if let precedent = resultat.last, virage.aMetres - precedent.aMetres < ecartEntreDeuxVirages {
                if virage.angle > precedent.angle { resultat[resultat.count - 1] = virage }
                continue
            }
            resultat.append(virage)
        }
        return resultat
    }

    /// La distance d'un point à un segment, et la part du segment où tombe sa projection, dans un
    /// repère plan local (à l'échelle d'une rue, la courbure ne compte pas).
    static func projection(_ x: Point, sur a: Point, _ b: Point) -> (distance: Double, part: Double) {
        let echelleLng = cos(a.lat * .pi / 180) * rayonTerrestre * .pi / 180
        let echelleLat = rayonTerrestre * .pi / 180
        let bx = (b.lng - a.lng) * echelleLng, by = (b.lat - a.lat) * echelleLat
        let xx = (x.lng - a.lng) * echelleLng, xy = (x.lat - a.lat) * echelleLat
        let longueur2 = bx * bx + by * by
        let part = longueur2 > 0 ? min(1, max(0, (xx * bx + xy * by) / longueur2)) : 0
        let dx = xx - part * bx, dy = xy - part * by
        return (sqrt(dx * dx + dy * dy), part)
    }

    // MARK: La course

    /// Une nouvelle position. Rend l'annonce à faire, s'il y en a une.
    mutating func avancer(lat: Double, lng: Double) -> Annonce? {
        let x = Point(lat: lat, lng: lng)
        // D'abord un peu en arrière et loin en avant ; hors du parcours, partout.
        let debut = horsParcours ? 0 : max(0, indice - 5)
        let fin = horsParcours ? points.count - 1 : min(points.count - 1, indice + 60)
        var meilleur: (i: Int, distance: Double, part: Double)?
        for i in debut..<max(debut + 1, fin) where i + 1 < points.count {
            let p = Self.projection(x, sur: points[i], points[i + 1])
            if meilleur.map({ p.distance < $0.distance }) ?? true { meilleur = (i, p.distance, p.part) }
        }
        guard let meilleur else { return nil }

        if meilleur.distance > Self.distanceHorsParcours {
            secondesLoin += 1
            if !horsParcours && secondesLoin >= Self.secondesAvantDeDireHorsParcours {
                horsParcours = true
                return .horsParcours
            }
            return nil
        }
        secondesLoin = 0
        let deRetour = horsParcours && meilleur.distance <= Self.distanceSurLeParcours
        if horsParcours && !deRetour { return nil }
        horsParcours = false
        indice = meilleur.i
        progression = cumul[meilleur.i] + (cumul[meilleur.i + 1] - cumul[meilleur.i]) * meilleur.part
        if deRetour { return .deRetour }

        if !arriveeAnnoncee, restant <= Self.distanceDArrivee {
            arriveeAnnoncee = true
            return .arrivee
        }
        for (rang, virage) in virages.enumerated() where !viragesAnnonces.contains(rang) {
            let reste = virage.aMetres - progression
            guard reste >= Self.annonceAuPlusTard else { continue }
            guard reste <= Self.annonceAuPlusTot else { break }
            viragesAnnonces.insert(rang)
            return .virage(aGauche: virage.aGauche, dansMetres: Int((reste / 10).rounded()) * 10)
        }
        return nil
    }

    /// La phrase de l'annonce, dans la langue du téléphone.
    static func phrase(_ annonce: Annonce) -> String {
        switch annonce {
        case .virage(let aGauche, let dans):
            return aGauche ? String(localized: "Dans \(dans) m, à gauche.")
                           : String(localized: "Dans \(dans) m, à droite.")
        case .horsParcours: return String(localized: "Tu t'éloignes du parcours.")
        case .deRetour: return String(localized: "Te revoilà sur le parcours.")
        case .arrivee: return String(localized: "Fin du parcours.")
        }
    }
}
