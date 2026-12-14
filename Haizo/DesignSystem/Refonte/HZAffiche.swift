import SwiftUI

/// L'affiche d'une sortie, en points de l'affiche (360 × 640, le format story). Voir
/// `AfficheDeSortie` pour ce qu'elle dit, et `AfficheDeSortieVue` pour son dessin.
///
/// # SES COULEURS NE SONT PAS NOUVELLES
///
/// Chaque teinte est une couleur que l'app porte déjà ailleurs : l'accent choisi (l'aube), la
/// feuille blanche (le jour), le violet de la sortie longue (le soir), le noir des écrans sombres
/// (la nuit), et les fonds des disciplines (trail, vélo et nage, HYROX). L'affiche n'invente pas
/// une palette : elle rejoue celle de l'app, et c'est ce qui la fait reconnaître.
///
/// Une affiche se dessine toujours de la même façon, quel que soit le mode de l'écran : c'est une
/// image qu'on partage, pas une page de l'app. D'où `blanc` et `encreFixe`, et jamais `feuille`
/// ni `encre`, qui changent la nuit.
enum HZAffiche {
    static let largeur: CGFloat = 360
    static let hauteur: CGFloat = 640
    static let taille = CGSize(width: largeur, height: hauteur)
    static let marge: CGFloat = 22
    static let margeDuHaut: CGFloat = 22

    /// La zone du tracé, selon la composition.
    static let hauteurDuTrace: CGFloat = 300
    static let hauteurDuTraceAmple: CGFloat = 360
    static let hauteurDuTraceSousLeNombre: CGFloat = 250
    static let auDessusDuTrace: CGFloat = 26
    static let traitDuTrace: CGFloat = 6
    static let traitDuLisere: CGFloat = 11

    static let entreLeNombreEtLeTitre: CGFloat = 6
    static let entreLeTitreEtLaLigne: CGFloat = 4
    static let auDessusDesBarres: CGFloat = 20
    static let hauteurDesBarres: CGFloat = 40
    static let entreLesBarres: CGFloat = 3
    static let barresAuPlus = 30
    static let reductionDuNombre: CGFloat = 0.4
    static let lignesDuTitre = 2
    /// Pour centrer : la moitié de l'écart.
    static let moitie: CGFloat = 2
    /// Le contour d'un jour manqué, dans la mosaïque de la course.
    static let traitDUnJourManque: CGFloat = 1.5

    /// Le carré où se dessine le tracé : le plus grand qui tient dans la zone, centré, moins
    /// l'épaisseur du liseré pour qu'il ne soit pas coupé au bord.
    static func carreDuTrace(dans taille: CGSize) -> (origine: CGPoint, cote: CGFloat) {
        let cote = max(0, min(taille.width, taille.height) - traitDuLisere)
        return (CGPoint(x: (taille.width - cote) / moitie, y: (taille.height - cote) / moitie), cote)
    }

    /// Une bande sur deux est voilée, en commençant par la première.
    static func bandeVoilee(_ rang: Int) -> Bool { rang.isMultiple(of: 2) }

    /// HYROX sans tracé : huit bandes, une par station.
    static let bandesHyrox = 8
    static let hauteurDesBandes: CGFloat = 330
    static let auDessusDesBandes: CGFloat = 70

    /// Le rayon d'une affiche posée dans l'app (l'aperçu, la collection). L'image partagée n'en a
    /// pas : c'est l'application qui la reçoit qui l'arrondit, ou pas.
    static let rayonDansLApp: CGFloat = 14
    static let rayonDansLaCollection: CGFloat = 8
    static let colonnesDeLaCollection = 3
    static let entreLesAffiches: CGFloat = 8
    /// L'affiche de la course, en petit sur l'accueil, et en grand dans sa feuille.
    static let largeurSurLAccueil: CGFloat = 88
    static let largeurDansLaFeuille: CGFloat = 300
    /// Sur le profil : les trois dernières affiches, et ce qu'elles mesurent.
    static let affichesSurLeProfil = 3
    static let sousLeTitreDuProfil: CGFloat = 12

    struct Palette {
        let fond: Color
        let encre: Color
        let chiffre: Color
        let trace: Color
        let lisere: Color
        let barre: Color
    }

    static func palette(_ teinte: AfficheDeSortie.Teinte) -> Palette {
        switch teinte {
        case .aube:
            return Palette(fond: HZCouleur.accent, encre: HZCouleur.encreSurAccent, chiffre: HZCouleur.encreSurAccent,
                           trace: HZCouleur.blanc, lisere: HZCouleur.encreFixe, barre: HZCouleur.encreSurAccent)
        case .jour:
            return Palette(fond: HZCouleur.blanc, encre: HZCouleur.encreFixe, chiffre: HZCouleur.accent,
                           trace: HZCouleur.encreFixe, lisere: HZCouleur.blanc, barre: HZCouleur.encreFixe)
        case .soir:
            return sur(HZIntensite.longue.couleur)
        case .nuit:
            return Palette(fond: HZCouleur.noir, encre: HZCouleur.blanc, chiffre: HZCouleur.accent,
                           trace: HZCouleur.accent, lisere: HZCouleur.noir, barre: HZCouleur.accent)
        case .trail:
            return sur(HZDiscipline.trail.fond)
        case .velo, .nage:
            return sur(HZDiscipline.triathlon.fond)
        case .hyrox:
            return sur(HZDiscipline.hyrox.fond)
        }
    }

    /// Une teinte pleine et sombre : tout s'écrit en blanc dessus (contraste vérifié par
    /// `check_contraste.py` pour chaque fond de discipline).
    private static func sur(_ fond: Color) -> Palette {
        Palette(fond: fond, encre: HZCouleur.blanc, chiffre: HZCouleur.blanc,
                trace: HZCouleur.blanc, lisere: fond, barre: HZCouleur.blanc)
    }
}
