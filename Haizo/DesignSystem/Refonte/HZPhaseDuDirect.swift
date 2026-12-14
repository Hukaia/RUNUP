import SwiftUI

/// LA COULEUR DE LA PHASE, PENDANT UN FRACTIONNÉ (deuxième passe, 14 décembre 2026).
///
/// En courant, on lit l'écran d'un coup d'œil, souvent de loin, au soleil : la couleur doit
/// parler avant le chiffre. Pendant un fractionné, le panneau prend la couleur de la phase :
/// l'accent plein pendant l'effort, le bleu de la récupération pendant la récup. Une sortie
/// continue, l'échauffement et le retour au calme gardent le noir.
///
/// Rien de nouveau dans la palette : l'accent choisi, la teinte « récupération » des intensités.
/// Sur l'accent, tout s'écrit à son encre (`HZAccent.encre`, qui y tient 4,5:1) ; sur le bleu, en
/// blanc (5,4:1). Le mot « Accélère » ou « Ralentis » reste écrit : la couleur ne remplace jamais
/// ce qui est dit.
enum HZPhaseDuDirect: Equatable {
    case libre
    case effort
    case recuperation

    static func de(_ segment: LiveRunViewModel.IntervalSegment?, suitLePlan: Bool) -> HZPhaseDuDirect {
        guard suitLePlan, let segment else { return .libre }
        switch segment {
        case .rep: return .effort
        case .recovery: return .recuperation
        case .warmup, .cooldown: return .libre
        }
    }

    var fond: Color {
        switch self {
        case .libre: return HZCouleur.noirFranc
        case .effort: return HZCouleur.accent
        case .recuperation: return HZIntensite.recuperation.couleur
        }
    }

    /// Le texte principal et les mesures.
    var encre: Color {
        switch self {
        case .libre, .recuperation: return HZCouleur.blanc
        case .effort: return HZCouleur.encreSurAccent
        }
    }

    /// Les libellés. Sur une couleur pleine, la même encre : un gris n'y tiendrait pas.
    var secondaire: Color {
        switch self {
        case .libre: return HZCouleur.secondaireSurSombre
        case .effort, .recuperation: return encre
        }
    }

    /// Le grand chiffre de l'allure.
    var chiffre: Color {
        self == .libre ? HZCouleur.accent : encre
    }

    /// « Accélère », « Ralentis » : l'accent sur le noir, l'encre sur une couleur.
    var alerte: Color { chiffre }

    var barreFaite: Color { encre }
    var barreEteinte: Color { self == .libre ? HZCouleur.filetSombre : HZCouleur.voile }
    var barreCourante: Color {
        switch self {
        case .libre, .recuperation: return HZCouleur.accent
        case .effort: return HZCouleur.blanc
        }
    }
    var filet: Color { self == .libre ? HZCouleur.filetSombre : HZCouleur.voile }
}

/// Le bandeau du kilomètre : il passe une seconde et demie, puis s'efface.
enum HZBandeauDuKilometre {
    static let duree: Duration = .milliseconds(1600)
    static let marge: CGFloat = 16
    static let rayon: CGFloat = 18
    static let entreLesLignes: CGFloat = 2
}
