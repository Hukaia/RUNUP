import SwiftUI

/// LA TUILE QUI S'OUVRE EN PAGE (deuxième passe, 14 décembre 2026).
///
/// Toucher la tuile d'une course l'agrandit jusqu'à sa page, et la page se referme dans sa tuile
/// (`navigationTransition(.zoom)`, iOS 18). On garde l'endroit d'où l'on vient sous les yeux, au
/// lieu d'une page qui tombe d'en haut. Sur iOS 17, la présentation reste celle d'avant : la
/// transition n'existe pas, et rien ne la simule.
///
/// La source et la page partagent un identifiant dans un même espace de noms : une même course
/// peut apparaître dans deux rangées d'un écran, l'identifiant dit donc aussi la rangée.
struct HZSourceDeZoom: ViewModifier {
    let id: String
    let espace: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.matchedTransitionSource(id: id, in: espace)
        } else {
            content
        }
    }
}

struct HZDestinationDeZoom: ViewModifier {
    let id: String
    let espace: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.navigationTransition(.zoom(sourceID: id, in: espace))
        } else {
            content
        }
    }
}

extension View {
    func hzSourceDeZoom(_ id: String, dans espace: Namespace.ID) -> some View {
        modifier(HZSourceDeZoom(id: id, espace: espace))
    }

    func hzDestinationDeZoom(_ id: String, dans espace: Namespace.ID) -> some View {
        modifier(HZDestinationDeZoom(id: id, espace: espace))
    }
}
