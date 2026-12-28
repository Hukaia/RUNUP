import SwiftUI

/// LA CARTE DES MUSCLES (28 décembre 2026) : une silhouette de face et une de dos, chaque muscle
/// teinté selon le nombre de séries qu'il a reçues (voir `CarnetDeForce.niveau`).
///
/// Dessinée à la main dans un repère de 100 × 220, puis mise à l'échelle : des capsules et des
/// ellipses, pas une anatomie. Elle dit OÙ l'on a travaillé, pas comment le corps est fait. Les
/// parties qui ne sont pas des muscles suivis (tête, cou, bassin, tibias) restent neutres.
struct HZCarteDesMuscles: View {
    /// Le nombre de séries par muscle.
    let series: [Muscle: Int]
    var hauteur: CGFloat = HZCarnet.hauteurDeLaSilhouette

    private struct Piece {
        let muscle: Muscle?
        let rect: CGRect
        let ellipse: Bool
    }

    /// Le repère : 100 de large, 220 de haut.
    private static let largeurDuRepere: CGFloat = 100
    private static let hauteurDuRepere: CGFloat = 220
    private static let opacites: [Double] = [0, 0.35, 0.65, 1]

    private static func r(_ x: CGFloat, _ y: CGFloat, _ l: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: x, y: y, width: l, height: h)
    }

    private static let communes: [Piece] = [
        Piece(muscle: nil, rect: r(40, 0, 20, 22), ellipse: true),
        Piece(muscle: nil, rect: r(45, 20, 10, 10), ellipse: false),
        Piece(muscle: .epaules, rect: r(21, 30, 17, 14), ellipse: true),
        Piece(muscle: .epaules, rect: r(62, 30, 17, 14), ellipse: true),
        Piece(muscle: .avantBras, rect: r(11, 76, 10, 30), ellipse: false),
        Piece(muscle: .avantBras, rect: r(79, 76, 10, 30), ellipse: false),
        Piece(muscle: nil, rect: r(35, 84, 30, 12), ellipse: false),
    ]

    private static let face: [Piece] = communes + [
        Piece(muscle: .pectoraux, rect: r(33, 33, 16, 18), ellipse: false),
        Piece(muscle: .pectoraux, rect: r(51, 33, 16, 18), ellipse: false),
        Piece(muscle: .abdominaux, rect: r(37, 53, 26, 30), ellipse: false),
        Piece(muscle: .bras, rect: r(15, 44, 11, 30), ellipse: false),
        Piece(muscle: .bras, rect: r(74, 44, 11, 30), ellipse: false),
        Piece(muscle: .quadriceps, rect: r(32, 98, 16, 50), ellipse: false),
        Piece(muscle: .quadriceps, rect: r(52, 98, 16, 50), ellipse: false),
        Piece(muscle: nil, rect: r(34, 152, 11, 50), ellipse: false),
        Piece(muscle: nil, rect: r(55, 152, 11, 50), ellipse: false),
    ]

    private static let dos: [Piece] = communes + [
        Piece(muscle: .dos, rect: r(33, 33, 34, 30), ellipse: false),
        Piece(muscle: .lombaires, rect: r(38, 65, 24, 17), ellipse: false),
        Piece(muscle: .bras, rect: r(15, 44, 11, 30), ellipse: false),
        Piece(muscle: .bras, rect: r(74, 44, 11, 30), ellipse: false),
        Piece(muscle: .fessiers, rect: r(33, 86, 17, 18), ellipse: true),
        Piece(muscle: .fessiers, rect: r(50, 86, 17, 18), ellipse: true),
        Piece(muscle: .ischios, rect: r(32, 106, 16, 44), ellipse: false),
        Piece(muscle: .ischios, rect: r(52, 106, 16, 44), ellipse: false),
        Piece(muscle: .mollets, rect: r(33, 152, 13, 42), ellipse: true),
        Piece(muscle: .mollets, rect: r(54, 152, 13, 42), ellipse: true),
    ]

    var body: some View {
        HStack(alignment: .top, spacing: HZCarnet.entreLesSilhouettes) {
            silhouette(Self.face, legende: String(localized: "Face"))
            silhouette(Self.dos, legende: String(localized: "Dos"))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(resume)
    }

    private func silhouette(_ pieces: [Piece], legende: String) -> some View {
        let echelle = hauteur / Self.hauteurDuRepere
        return VStack(spacing: HZEspace.entrePilules) {
            Canvas { contexte, _ in
                for piece in pieces {
                    let rect = CGRect(x: piece.rect.minX * echelle, y: piece.rect.minY * echelle,
                                      width: piece.rect.width * echelle, height: piece.rect.height * echelle)
                    let forme = piece.ellipse
                        ? Path(ellipseIn: rect)
                        : Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) / 2)
                    contexte.fill(forme, with: .color(couleur(piece.muscle)))
                }
            }
            .frame(width: Self.largeurDuRepere * echelle, height: hauteur)
            Text(legende)
                .hzTexte(.c12, .semi)
                .foregroundStyle(HZCouleur.secondaireSurClair)
        }
    }

    private func couleur(_ muscle: Muscle?) -> Color {
        guard let muscle else { return HZCouleur.filetFeuille }
        let niveau = CarnetDeForce.niveau(series: series[muscle] ?? 0)
        guard niveau > 0 else { return HZCouleur.filetGroupe }
        return HZCouleur.accent.opacity(Self.opacites[min(niveau, Self.opacites.count - 1)])
    }

    private var resume: String {
        let travailles = Muscle.allCases.filter { (series[$0] ?? 0) > 0 }
        guard !travailles.isEmpty else { return String(localized: "Aucun muscle travaillé") }
        return travailles.map { "\($0.libelle) : \(series[$0] ?? 0)" }.joined(separator: ", ")
    }
}

/// La légende de la carte : trois pastilles, du moins au plus.
struct HZLegendeDesMuscles: View {
    var body: some View {
        HStack(spacing: HZEspace.groupe) {
            pastille(0.35, String(localized: "1 à 4 séries"))
            pastille(0.65, String(localized: "5 à 9"))
            pastille(1, String(localized: "10 et plus"))
        }
        .hzTexte(.c12, .semi)
        .foregroundStyle(HZCouleur.secondaireSurClair)
    }

    private func pastille(_ opacite: Double, _ libelle: String) -> some View {
        HStack(spacing: HZEspace.entrePilules) {
            Circle().fill(HZCouleur.accent.opacity(opacite))
                .frame(width: HZCarnet.pastilleDeLegende, height: HZCarnet.pastilleDeLegende)
            Text(libelle)
        }
    }
}
