import SwiftUI

/// La grille de l'année : une case par jour. Voir `AnneeEnCases`.
///
/// L'écart entre deux cases est une fraction de la case : les proportions de la grille sont alors
/// exactes à toute largeur, et elle se réserve sa hauteur sans avoir à la mesurer.
struct HZAnnee: View {
    let cases: [[Int]]

    /// L'écart entre deux cases, en fraction de leur côté.
    static let ecartRelatif: CGFloat = 0.22
    static let rayonRelatif: CGFloat = 0.25
    /// La case de chaque niveau : le gris de la tuile, puis l'accent de plus en plus plein.
    static let opacites: [Double] = [0, 0.35, 0.65, 1]

    /// La longueur de `n` cases et de leurs `n - 1` écarts, pour une case de côté un.
    static func etendue(_ n: CGFloat) -> CGFloat {
        let ecarts = n - 1
        return n + ecarts * ecartRelatif
    }

    private var colonnes: CGFloat { CGFloat(max(1, cases.count)) }
    private var rangees: CGFloat { CGFloat(AnneeEnCases.joursParSemaine) }

    var body: some View {
        Canvas { contexte, taille in
            let cote = taille.width / Self.etendue(colonnes)
            let pas = cote * (1 + Self.ecartRelatif)
            for (semaine, jours) in cases.enumerated() {
                for (jour, niveau) in jours.enumerated() where niveau != AnneeEnCases.horsPeriode {
                    let cadre = CGRect(x: CGFloat(semaine) * pas, y: CGFloat(jour) * pas, width: cote, height: cote)
                    let couleur = niveau <= 0
                        ? HZCouleur.surfaceClaire
                        : HZCouleur.accent.opacity(Self.opacites[min(niveau, Self.opacites.count - 1)])
                    contexte.fill(Path(roundedRect: cadre, cornerRadius: cote * Self.rayonRelatif), with: .color(couleur))
                }
            }
        }
        .aspectRatio(Self.etendue(colonnes) / Self.etendue(rangees), contentMode: .fit)
        .accessibilityHidden(true)
    }
}
