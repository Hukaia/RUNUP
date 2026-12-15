import SwiftUI

/// DE VRAIES MÉDAILLES (deuxième passe, 14 décembre 2026).
///
/// Un badge gagné était un disque noir, le même pour tous : on ne distinguait pas une série d'un
/// marathon sans lire. Une médaille prend la couleur de sa famille, et un cercle intérieur la
/// fait lire comme une médaille plutôt qu'une pastille. Un badge à gagner reste gris.
///
/// Les familles, et leur couleur, toutes déjà dans l'app :
/// - **la régularité** (séries, nombre de sorties, la première) : l'accent ;
/// - **la distance** (cumuls, semi, marathon) : le violet de la sortie longue ;
/// - **le terrain** (dénivelé) : le vert du trail ;
/// - **les moments** (lève-tôt, nuit) : le bleu du triathlon ;
/// - **la vitesse** (fractionné) : l'orange de HYROX.
enum HZMedaille {
    enum Famille: Equatable {
        case regularite, distance, terrain, moments, vitesse
    }

    static func famille(cle: String) -> Famille {
        let c = cle.lowercased()
        if c.hasPrefix("distance") || c.contains("marathon") { return .distance }
        if c.hasPrefix("elevation") { return .terrain }
        if c.hasPrefix("early") || c.hasPrefix("night") { return .moments }
        if c.hasPrefix("interval") { return .vitesse }
        return .regularite
    }

    static func teinte(_ famille: Famille) -> Color {
        switch famille {
        case .regularite: return HZCouleur.accent
        case .distance: return HZIntensite.longue.couleur
        case .terrain: return HZDiscipline.trail.fond
        case .moments: return HZDiscipline.triathlon.fond
        case .vitesse: return HZDiscipline.hyrox.fond
        }
    }

    /// Le symbole sur la médaille : l'encre de l'accent sur l'accent, le blanc sur les autres.
    static func encre(_ famille: Famille) -> Color {
        famille == .regularite ? HZCouleur.encreSurAccent : HZCouleur.blanc
    }

    /// Le cercle intérieur, en fraction du côté, et son trait.
    static let cercleInterieur: CGFloat = 0.8
    static let traitDuCercle: CGFloat = 1.5
    /// Le reflet de la célébration : sa largeur en fraction du côté, sa pente, son passage (après
    /// l'apparition de la médaille).
    static let largeurDuReflet: CGFloat = 0.28
    static let penteDuReflet = Angle.degrees(20)
    static let passageDuReflet = Animation.easeInOut(duration: 0.9).delay(0.5)
}
