import CoreGraphics
import Foundation

/// L'AFFICHE D'UNE SORTIE (chantier « la signature », 14 décembre 2026).
///
/// Chaque sortie devient une affiche, composée par l'app à partir de ses propres données. Deux
/// sorties ne donnent pas la même : la couleur vient du moment et de la discipline, la
/// composition de la sortie elle-même, l'image de son tracé, les barres du bas de ses kilomètres.
/// Elles sont numérotées et forment la collection.
///
/// # Ce qui décide de quoi
///
/// - **La teinte** : la discipline d'abord (trail, vélo, nage, HYROX ont leur couleur), sinon le
///   moment de la journée, lu à l'heure du départ : l'aube (5 h à 9 h) prend l'accent choisi, le
///   jour la feuille blanche, le soir (17 h à 21 h) le violet de la sortie longue, la nuit le noir.
/// - **La composition**, parmi trois, se tire de la minute du départ : stable d'un lancement à
///   l'autre (jamais `hashValue`, qui change à chaque lancement), et différente d'une sortie à
///   l'autre.
/// - **Le tracé** est celui qu'on partagerait : rogné de 300 m à chaque bout
///   (`RouteGeometry.shareablePayload`), pour que le domicile ne s'y voie pas. C'est l'appelant
///   qui le rogne ; ici, il est seulement projeté et réduit à quelques centaines de points.
/// - **Les barres** sont les kilomètres : plus haute, plus rapide (`HZSplits.fractions`, la même
///   lecture que l'écran de fin de sortie).
/// - **Le numéro** est le rang de la sortie dans l'historique, la première valant 1.
///
/// Une sortie sans distance (renforcement, HYROX en salle) a son affiche aussi : la durée prend
/// la place du grand chiffre, et un HYROX sans tracé porte ses huit bandes, une par station.
struct AfficheDeSortie: Equatable {

    enum Teinte: String, Equatable, CaseIterable {
        case aube, jour, soir, nuit, trail, velo, nage, hyrox
    }

    enum Composition: Int, Equatable, CaseIterable {
        /// Le tracé en haut, le chiffre en bas.
        case traceEnHaut
        /// Le chiffre en haut, le tracé dessous.
        case nombreEnHaut
        /// Le tracé occupe plus de place, le chiffre en bas.
        case traceAmple
    }

    var teinte: Teinte
    var composition: Composition
    /// « 12,4 », ou une durée (« 52 min ») quand la sortie n'a pas de distance.
    var nombre: String
    /// « km », ou rien quand le nombre est une durée.
    var unite: String?
    var titre: String
    /// La date et l'heure, et le dénivelé quand il compte : « 13 déc. · 10:41 · 1 240 m D+ ».
    var ligne: String
    /// Les kilomètres, de 0 (le plus lent) à 1 (le plus rapide), au plus `HZAffiche.barresAuPlus`.
    var barres: [Double]
    /// Le tracé dans un carré unité, proportions gardées, centré. Vide sans tracé partageable.
    var trace: [CGPoint]
    var numero: Int
    /// HYROX sans tracé : l'affiche porte les huit bandes des stations.
    var bandesHyrox: Bool

    // MARK: - La composition

    static func composer(date: Date, distanceKm: Double, dureeSecondes: Int, splits: [String],
                         traceRognee: [(lat: Double, lng: Double)], discipline: Discipline,
                         estHyrox: Bool, titre: String, deniveleM: Int, numero: Int,
                         calendrier: Calendar = .current, locale: Locale = .current) -> AfficheDeSortie {
        let heure = calendrier.component(.hour, from: date)
        let trace = traceNormalisee(traceRognee)
        let (nombre, unite) = nombreEtUnite(distanceKm: distanceKm, dureeSecondes: dureeSecondes, locale: locale)
        return AfficheDeSortie(
            teinte: teinte(discipline: discipline, estHyrox: estHyrox, heure: heure),
            composition: composition(date: date),
            nombre: nombre,
            unite: unite,
            titre: titre,
            ligne: ligne(date: date, deniveleM: deniveleM, calendrier: calendrier, locale: locale),
            barres: barres(splits),
            trace: trace,
            numero: max(1, numero),
            bandesHyrox: estHyrox && trace.isEmpty
        )
    }

    static func moment(heure: Int) -> Teinte {
        switch heure {
        case 5..<9: return .aube
        case 9..<17: return .jour
        case 17..<21: return .soir
        default: return .nuit
        }
    }

    static func teinte(discipline: Discipline, estHyrox: Bool, heure: Int) -> Teinte {
        if estHyrox { return .hyrox }
        switch discipline {
        case .trail: return .trail
        case .bike: return .velo
        case .swim: return .nage
        case .run: return moment(heure: heure)
        }
    }

    static func composition(date: Date) -> Composition {
        let minute = Int((date.timeIntervalSince1970 / 60).rounded(.down))
        let rang = ((minute % Composition.allCases.count) + Composition.allCases.count) % Composition.allCases.count
        return Composition(rawValue: rang) ?? .traceEnHaut
    }

    /// Le grand chiffre. Une décimale sous cent kilomètres, et pas de « ,0 » : « 10 » plutôt que
    /// « 10,0 », qui se lit comme une mesure d'appareil et pas comme une affiche.
    static func nombreEtUnite(distanceKm: Double, dureeSecondes: Int, locale: Locale) -> (String, String?) {
        guard distanceKm >= 0.1 else {
            let minutes = max(0, dureeSecondes) / 60
            if minutes >= 60 {
                return (String(format: "%d:%02d", locale: locale, minutes / 60, minutes % 60), nil)
            }
            return (String(localized: "\(minutes) min"), nil)
        }
        let arrondi = (distanceKm * 10).rounded() / 10
        let entier = arrondi.rounded() == arrondi || distanceKm >= 100
        let texte = (entier ? arrondi.rounded() : arrondi)
            .formatted(.number.precision(.fractionLength(entier ? 0 : 1)).locale(locale).grouping(.never))
        return (texte, String(localized: "km"))
    }

    static func ligne(date: Date, deniveleM: Int, calendrier: Calendar, locale: Locale) -> String {
        // Le fuseau du calendrier, pas celui de l'appareil par défaut : c'est l'heure que la teinte
        // a lue (`component(.hour)`), et l'affiche ne doit pas dire 7 h sur un fond de nuit.
        let base = Date.FormatStyle(locale: locale, calendar: calendrier, timeZone: calendrier.timeZone)
        let jour = date.formatted(base.day().month(.abbreviated))
        let heure = date.formatted(base.hour().minute())
        var morceaux = [jour, heure]
        if deniveleM >= 50 {
            morceaux.append(String(localized: "\(deniveleM.formatted(.number.locale(locale))) m D+"))
        }
        return morceaux.joined(separator: " · ")
    }

    /// Les kilomètres en barres, regroupés deux à deux (ou plus) au-delà de trente : un ultra de
    /// cent kilomètres ferait cent traits illisibles.
    static func barres(_ splits: [String]) -> [Double] {
        let fractions = HZSplits.fractions(splits)
        let plafond = HZAffiche.barresAuPlus
        guard fractions.count > plafond else { return fractions }
        let paquet = Int((Double(fractions.count) / Double(plafond)).rounded(.up))
        return stride(from: 0, to: fractions.count, by: paquet).map { debut in
            let groupe = fractions[debut..<min(debut + paquet, fractions.count)]
            return groupe.reduce(0, +) / Double(groupe.count)
        }
    }

    /// Le tracé projeté (longitude corrigée de la latitude), mis à l'échelle dans un carré unité
    /// en gardant ses proportions, centré, et réduit à `maximum` points.
    static func traceNormalisee(_ points: [(lat: Double, lng: Double)], maximum: Int = 240) -> [CGPoint] {
        guard points.count >= 2 else { return [] }
        let pas = max(1, points.count / maximum)
        var retenus = stride(from: 0, to: points.count, by: pas).map { points[$0] }
        if let dernier = points.last, retenus.last.map({ $0 != dernier }) ?? true { retenus.append(dernier) }
        let latMoyenne = retenus.map(\.lat).reduce(0, +) / Double(retenus.count)
        let k = cos(latMoyenne * .pi / 180)
        let xy = retenus.map { CGPoint(x: $0.lng * k, y: -$0.lat) }
        guard let minX = xy.map(\.x).min(), let maxX = xy.map(\.x).max(),
              let minY = xy.map(\.y).min(), let maxY = xy.map(\.y).max() else { return [] }
        let largeur = maxX - minX, hauteur = maxY - minY
        let cote = max(largeur, hauteur)
        guard cote > 0 else { return [] }
        let decalageX = (1 - largeur / cote) / 2, decalageY = (1 - hauteur / cote) / 2
        return xy.map { CGPoint(x: (($0.x - minX) / cote) + decalageX, y: (($0.y - minY) / cote) + decalageY) }
    }
}
