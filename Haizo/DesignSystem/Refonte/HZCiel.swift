import SwiftUI

/// Les mesures des images vues du ciel. Voir `VuesDuCiel`.
enum HZCiel {
    /// Le côté de la zone montrée autour du centre d'une ville, en mètres.
    static let etendueDUneVille: Double = 5000
    static let echelle: CGFloat = 2
    /// La photo du ciel, entièrement en niveaux de gris avant d'être teintée.
    static let niveauxDeGris: Double = 1
    /// Le liseré sous un tracé, en multiple de son épaisseur.
    static let rapportDuLisere: CGFloat = 1.8
    /// La taille de l'image du haut d'une page de course, en points.
    static let tailleDuHautDeCourse = CGSize(width: 430, height: 380)
    /// Les rues du profil.
    static let tailleDesRues = CGSize(width: 430, height: 420)
    static let traitDesRues: CGFloat = 2.5
    /// Combien de sorties dessinent les rues du profil.
    static let sortiesDesRues = 40
    /// Ce que le voile retire au plan sous le texte blanc du profil.
    static let voileDesRues: CGFloat = 0.45

    /// La couleur par laquelle l'image est multipliée : ses blancs deviennent cette couleur, ses
    /// noirs restent noirs. Le point le plus clair de l'image est donc la teinte elle-même, et
    /// tout ce qui tenait 4,5:1 en blanc sur la teinte (`check_contraste.py`) y tient encore.
    static func teinte(_ discipline: HZDiscipline) -> Color {
        discipline == .route ? HZCouleur.pointEteint : discipline.fond
    }

    // MARK: La photo d'une sortie

    /// Le tracé posé sur la photo : sa marge au bord, son trait, son liseré.
    static let margeDuTraceSurLaPhoto: CGFloat = 36
    static let traitSurLaPhoto: CGFloat = 5
    static let lisereSurLaPhoto: CGFloat = 9
    /// Le temps que met le tracé à se dessiner, du départ à l'arrivée.
    static let dessinDuTrace = Animation.easeInOut(duration: 1.1)
    /// La photo gardée : son plus grand côté EN PIXELS, et sa compression.
    static let coteMaxDeLaPhoto: CGFloat = 1800
    static let qualiteDeLaPhoto: CGFloat = 0.8
    /// Un pixel par point : `coteMaxDeLaPhoto` compte des pixels, pas des points d'écran (×3).
    static let echelleDeLaPhoto: CGFloat = 1
}
