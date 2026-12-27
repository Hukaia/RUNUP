import SwiftUI
import UIKit
import XCTest
@testable import Haizo

/// LE TEXTE DU COACH SE LIT, LE JOUR COMME LA NUIT (27 décembre 2026).
///
/// En mode sombre, les messages de la coureuse et les suggestions sous la conversation étaient
/// blanc sur blanc : une couleur fixe (`blanc`) posée contre une couleur qui s'inverse la nuit
/// (`encre`). Rien ne calculait leur contraste : `check_contraste.py` ne regarde que l'accent.
/// Ces cas RÉSOLVENT les couleurs dans chaque apparence, comme l'écran le fait, et exigent le
/// seuil WCAG du texte normal.
final class ContrasteSombreTests: XCTestCase {

    private let seuil = 4.5

    private func contraste(_ a: Color, _ b: Color, _ style: UIUserInterfaceStyle) -> Double {
        func luminance(_ c: Color) -> Double {
            let ui = UIColor(c).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, alpha: CGFloat = 0
            ui.getRed(&r, green: &g, blue: &b, alpha: &alpha)
            func lineaire(_ v: CGFloat) -> Double {
                let v = Double(v)
                return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * lineaire(r) + 0.7152 * lineaire(g) + 0.0722 * lineaire(b)
        }
        let (la, lb) = (luminance(a), luminance(b))
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    func testLesBullesSeLisentDansLesDeuxApparences() {
        for auteur in [HZAuteurDeBulle.coach, .coureuse] {
            for style in [UIUserInterfaceStyle.light, .dark] {
                let c = contraste(auteur.texte, auteur.fond, style)
                XCTAssertGreaterThanOrEqual(c, seuil, "bulle \(auteur), apparence \(style.rawValue) : \(c)")
            }
        }
    }

    func testLesSuggestionsSeLisentDansLesDeuxApparences() {
        for fond in [HZFondDeFiltre.contour, .clair, .sombre] {
            for actif in [false, true] {
                // `.sombre` vit sur un écran noir quelle que soit l'apparence : ses deux couleurs
                // sont fixes, et le contrôle vaut pour les deux.
                for style in [UIUserInterfaceStyle.light, .dark] {
                    let c = contraste(HZFiltre.encre(fond: fond, actif: actif),
                                      HZFiltre.remplissage(fond: fond, actif: actif), style)
                    XCTAssertGreaterThanOrEqual(c, seuil, "filtre \(fond) actif=\(actif), apparence \(style.rawValue) : \(c)")
                }
            }
        }
    }

    /// Le témoin : le calcul voit bien un blanc sur blanc, sinon les deux cas ci-dessus
    /// passeraient pour la mauvaise raison.
    func testLeCalculVoitUnBlancSurBlanc() {
        XCTAssertLessThan(contraste(HZCouleur.blanc, HZCouleur.encre, .dark), 1.2)
        XCTAssertGreaterThan(contraste(HZCouleur.blanc, HZCouleur.encre, .light), 15)
    }
}
