import SwiftUI
import UIKit

/// Un texte (« 42 », « 8+8 ») découpé en cases : le dessin de l'affiche de la course. Voir
/// `AfficheDeLaCourse`.
///
/// Le texte est rendu une fois, en petit, dans la police d'affichage de l'app (Archivo élargi,
/// graisse 800), puis échantillonné sur une grille : une case est gardée quand son centre tombe
/// dans une lettre. Le pas de la grille est cherché pour donner à peu près le nombre de cases
/// voulu ; l'écart est rattrapé par l'appelant, qui répartit les jours sur les cases.
enum HZMosaique {
    /// Le corps du rendu d'échantillonnage. Assez grand pour que les cases suivent les courbes.
    static let corpsDuRendu: CGFloat = 200
    static let pasMinimal: CGFloat = 2
    static let pasMaximal: CGFloat = 60
    static let incrementDuPas: CGFloat = 0.5
    /// Une case occupe cette part de son pas ; le reste est le joint entre deux cases.
    static let remplissage: CGFloat = 0.78
    static let arrondi: CGFloat = 0.22
    static let seuilDEncre: UInt8 = 128

    struct Grille: Equatable {
        /// Les centres des cases, en fraction de la largeur du texte (x et y), du bas vers le haut
        /// puis de gauche à droite : l'ordre dans lequel la mosaïque se remplit.
        let centres: [CGPoint]
        /// Le pas, en fraction de la largeur.
        let pas: CGFloat
        /// La hauteur du texte, en fraction de sa largeur.
        let rapport: CGFloat
    }

    static func grille(_ texte: String, cible: Int) -> Grille? {
        guard cible > 0, let image = rendu(texte) else { return nil }
        let (pixels, largeur, hauteur) = image
        var meilleure: (centres: [CGPoint], pas: CGFloat)?
        var pas = pasMinimal
        while pas <= pasMaximal {
            var centres: [CGPoint] = []
            var y = pas / 2
            while y < CGFloat(hauteur) {
                var x = pas / 2
                while x < CGFloat(largeur) {
                    let i = Int(y) * largeur + Int(x)
                    if i < pixels.count, pixels[i] >= seuilDEncre { centres.append(CGPoint(x: x, y: y)) }
                    x += pas
                }
                y += pas
            }
            if meilleure == nil || abs(centres.count - cible) < abs((meilleure?.centres.count ?? 0) - cible) {
                meilleure = (centres, pas)
            }
            if centres.count < cible { break }
            pas += incrementDuPas
        }
        guard let meilleure, !meilleure.centres.isEmpty else { return nil }
        let l = CGFloat(largeur)
        let ordonnes = meilleure.centres.sorted { a, b in a.y != b.y ? a.y > b.y : a.x < b.x }
        return Grille(centres: ordonnes.map { CGPoint(x: $0.x / l, y: $0.y / l) },
                      pas: meilleure.pas / l, rapport: CGFloat(hauteur) / l)
    }

    /// Le texte en niveaux de gris : blanc sur noir, une valeur par pixel, ligne par ligne.
    private static func rendu(_ texte: String) -> ([UInt8], Int, Int)? {
        let police = HZPolice.uiFonte(taille: corpsDuRendu, graisse: HZPolice.graisseDAffichage,
                                      largeur: HZPolice.largeurDAffichage, tabulaire: false)
        let attributs: [NSAttributedString.Key: Any] = [.font: police, .foregroundColor: UIColor.white]
        let taille = (texte as NSString).size(withAttributes: attributs)
        let largeur = Int(taille.width.rounded(.up)), hauteur = Int(taille.height.rounded(.up))
        guard largeur > 0, hauteur > 0,
              let contexte = CGContext(data: nil, width: largeur, height: hauteur, bitsPerComponent: 8,
                                       bytesPerRow: largeur, space: CGColorSpaceCreateDeviceGray(),
                                       bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        contexte.translateBy(x: 0, y: CGFloat(hauteur))
        contexte.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(contexte)
        (texte as NSString).draw(at: .zero, withAttributes: attributs)
        UIGraphicsPopContext()
        guard let donnees = contexte.data else { return nil }
        let pixels = Array(UnsafeBufferPointer(start: donnees.assumingMemoryBound(to: UInt8.self),
                                               count: largeur * hauteur))
        return (pixels, largeur, hauteur)
    }

    /// Largeur sur hauteur, pour réserver la place de la mosaïque. Carrée sans grille.
    static func largeurSurHauteur(_ grille: Grille?) -> CGFloat {
        guard let grille, grille.rapport > 0 else { return 1 }
        return 1 / grille.rapport
    }

    /// Combien de points vaut une largeur de texte, pour que la mosaïque tienne dans `taille`.
    static func echelle(_ grille: Grille, dans taille: CGSize) -> CGFloat {
        guard grille.rapport > 0 else { return taille.width }
        return min(taille.width, taille.height / grille.rapport)
    }

    /// Le jour qu'une case représente quand il y a plus (ou moins) de jours que de cases : la
    /// mosaïque est une image fidèle en proportion, le compte exact est écrit dessous.
    static func jour(deLaCase rang: Int, cases: Int, jours: Int) -> Int {
        guard cases > 0, jours > 0 else { return 0 }
        let milieu = (Double(rang) + 0.5) * Double(jours) / Double(cases)
        return min(jours - 1, max(0, Int(milieu)))
    }
}
