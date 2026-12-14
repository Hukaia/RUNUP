import SwiftUI

/// La séance en blocs : la largeur est la durée, la hauteur l'intensité. Voir `SeanceEnBlocs`.
///
/// Les couleurs sont celles des intensités de l'app : le vert facile, le bleu de récupération,
/// l'accent pour l'effort, qu'il soit court (un fractionné) ou soutenu (un tempo, moins haut). Les
/// blocs poussent depuis le bas à l'ouverture, l'un après l'autre.
struct HZBlocsDeSeance: View {
    let blocs: [SeanceEnBlocs.Bloc]
    @Environment(\.accessibilityReduceMotion) private var reduireLeMouvement
    @State private var pousses = false

    static let hauteur: CGFloat = 72
    static let ecart: CGFloat = 2
    static let rayon: CGFloat = 4
    static let largeurMinimale: CGFloat = 2
    /// Le retard entre deux blocs qui poussent.
    static let decalage: Double = 0.03
    static let rentre: CGFloat = 0
    static let sorti: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            let total = max(blocs.reduce(0) { $0 + $1.minutes }, .leastNonzeroMagnitude)
            let utile = max(0, geo.size.width - Self.ecart * CGFloat(max(0, blocs.count - 1)))
            HStack(alignment: .bottom, spacing: Self.ecart) {
                ForEach(Array(blocs.enumerated()), id: \.offset) { rang, bloc in
                    UnevenRoundedRectangle(topLeadingRadius: Self.rayon, topTrailingRadius: Self.rayon,
                                           style: .continuous)
                        .fill(Self.couleur(bloc.nature))
                        .frame(width: max(Self.largeurMinimale, utile * bloc.minutes / total),
                               height: geo.size.height * bloc.hauteur)
                        .scaleEffect(x: Self.sorti, y: pousses ? Self.sorti : Self.rentre, anchor: .bottom)
                        .animation(reduireLeMouvement ? nil : HZMouvement.ressort.delay(Double(rang) * Self.decalage),
                                   value: pousses)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottomLeading)
        }
        .frame(height: Self.hauteur)
        .onAppear { pousses = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texteAccessible)
    }

    static func couleur(_ nature: SeanceEnBlocs.Nature) -> Color {
        switch nature {
        case .facile: return HZIntensite.facile.couleur
        case .recuperation: return HZIntensite.recuperation.couleur
        case .effort, .soutenu: return HZCouleur.accent
        }
    }

    private var texteAccessible: String {
        let efforts = blocs.filter { $0.nature == .effort }.count
        if efforts > 0 {
            return String(localized: "La séance en blocs : \(efforts) efforts, entre un échauffement et un retour au calme")
        }
        if blocs.contains(where: { $0.nature == .soutenu }) {
            return String(localized: "La séance en blocs : un effort soutenu, entre un échauffement et un retour au calme")
        }
        return String(localized: "La séance en blocs : un effort continu, à allure facile")
    }
}
