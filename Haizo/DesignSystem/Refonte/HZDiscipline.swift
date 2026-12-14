import SwiftUI

/// L'IDENTITÉ D'UNE DISCIPLINE : sa couleur et son motif (chantier « plus stylée », 14 décembre 2026).
///
/// Les tuiles de course prenaient une couleur selon leur RANG dans la rangée (`HZIntensite`, vert,
/// bleu, violet, en boucle) : deux HYROX côte à côte n'avaient pas la même couleur, et une course
/// sur route pouvait être verte comme un trail. Faute de distance, la tuile écrivait « Hyrox » en
/// très grand. Charlotte a validé la maquette : chaque discipline a sa couleur et un motif tiré de son
/// terrain, et on la reconnaît avant de lire son nom.
///
/// - route : noir, l'asphalte, son marquage à l'accent ;
/// - trail : vert forêt, les courbes de niveau d'une carte de montagne ;
/// - triathlon : trois bandes de bleu, l'eau, la route, la course ;
/// - HYROX : orange brûlé, la grille des huit stations.
///
/// Aucune photo : des aplats et un motif dessiné, comme le reste de l'app. Le blanc posé dessus
/// (le mois, la distance) tient 4,5:1 sur chacune des couleurs de fond, la plus claire comprise (le
/// bleu de la bande du haut du triathlon).
enum HZDiscipline: String, CaseIterable {
    case route, trail, triathlon, hyrox

    /// La discipline d'une course du calendrier (`races.discipline`). Le duathlon et une valeur
    /// inconnue prennent la route : ils se courent sur le bitume.
    init(discipline: String) {
        switch discipline {
        case "trail": self = .trail
        case "triathlon": self = .triathlon
        case "hyrox": self = .hyrox
        default: self = .route
        }
    }

    /// Le fond plein de la tuile.
    var fond: Color {
        switch self {
        case .route: return Color(hex: 0x151517)
        case .trail: return Color(hex: 0x1F5A3D)
        case .triathlon: return Color(hex: 0x0F4FA8)
        case .hyrox: return Color(hex: 0xC2410C)
        }
    }

    /// Les trois bandes du triathlon, de haut en bas : l'eau, la route, la course.
    static let bandesDuTriathlon: [Color] = [Color(hex: 0x1E6FD9), Color(hex: 0x0F4FA8), Color(hex: 0x0A3A7D)]
    /// Les lignes de bord de la route.
    static let bordDeRoute = Color(hex: 0x2C2C2E)
    /// Les courbes de niveau du trail.
    static let courbeDeNiveau = Color(hex: 0x8FE0B0)
}

/// LE MOTIF D'UNE DISCIPLINE, dessiné à la taille de la tuile. Purement décoratif : caché à VoiceOver.
struct HZMotifDeDiscipline: View {
    let discipline: HZDiscipline

    var body: some View {
        Canvas { contexte, taille in
            let w = taille.width, h = taille.height
            switch discipline {
            case .route:
                contexte.fill(Path(CGRect(origin: .zero, size: taille)), with: .color(discipline.fond))
                for x in [w * HZMotif.bordGauche, w * HZMotif.bordDroit] {
                    contexte.fill(Path(CGRect(x: x, y: 0, width: HZMotif.traitDeBord, height: h)),
                                  with: .color(HZDiscipline.bordDeRoute))
                }
                // Le marquage central, à l'accent : des tirets réguliers, comme sur la chaussée.
                let pas = h * HZMotif.pasDuMarquage
                var y = -pas / 3
                while y < h {
                    let tiret = CGRect(x: w * HZMotif.marquage, y: y,
                                       width: HZMotif.largeurDuMarquage, height: pas * HZMotif.partDuTiret)
                    contexte.fill(Path(roundedRect: tiret, cornerRadius: HZMotif.arrondiDuTiret),
                                  with: .color(HZCouleur.accent))
                    y += pas
                }
            case .trail:
                contexte.fill(Path(CGRect(origin: .zero, size: taille)), with: .color(discipline.fond))
                // Des courbes de niveau autour d'un sommet en haut à droite, de plus en plus pâles.
                let sommet = CGPoint(x: w * HZMotif.sommetX, y: h * HZMotif.sommetY)
                for i in 0..<HZMotif.nombreDeCourbes {
                    let rayon = w * (HZMotif.premiereCourbe + Double(i) * HZMotif.ecartDesCourbes)
                    let ovale = CGRect(x: sommet.x - rayon * HZMotif.aplatissement, y: sommet.y - rayon,
                                       width: 2 * rayon * HZMotif.aplatissement, height: 2 * rayon)
                    let opacite = max(HZMotif.opaciteMinimale, HZMotif.opaciteDeDepart - Double(i) * HZMotif.perteParCourbe)
                    contexte.stroke(Path(ellipseIn: ovale),
                                    with: .color(HZDiscipline.courbeDeNiveau.opacity(opacite)),
                                    lineWidth: HZMotif.traitDeCourbe)
                }
            case .triathlon:
                let bande = h / Double(HZDiscipline.bandesDuTriathlon.count)
                for (i, couleur) in HZDiscipline.bandesDuTriathlon.enumerated() {
                    contexte.fill(Path(CGRect(x: 0, y: Double(i) * bande, width: w, height: bande + 1)),
                                  with: .color(couleur))
                }
                // Des vagues dans la bande de l'eau.
                for ligne in 0..<HZMotif.nombreDeVagues {
                    var vague = Path()
                    let base = bande * (HZMotif.premiereVague + Double(ligne) * HZMotif.ecartDesVagues)
                    vague.move(to: CGPoint(x: 0, y: base))
                    var x = 0.0
                    while x < w {
                        let demi = w * HZMotif.demiVague
                        vague.addQuadCurve(to: CGPoint(x: x + demi, y: base),
                                           control: CGPoint(x: x + demi / 2, y: base - HZMotif.creux))
                        vague.addQuadCurve(to: CGPoint(x: x + 2 * demi, y: base),
                                           control: CGPoint(x: x + 1.5 * demi, y: base + HZMotif.creux))
                        x += 2 * demi
                    }
                    contexte.stroke(vague, with: .color(HZCouleur.blanc.opacity(HZMotif.opaciteDesVagues)),
                                    lineWidth: HZMotif.traitDeVague)
                }
            case .hyrox:
                contexte.fill(Path(CGRect(origin: .zero, size: taille)), with: .color(discipline.fond))
                // Les huit stations : deux rangées de quatre, en haut à droite.
                let cote = w * HZMotif.coteDUneStation
                let ecart = cote * HZMotif.ecartDesStations
                let depart = CGPoint(x: w - HZMotif.margeDesStations - 4 * cote - 3 * ecart, y: HZMotif.margeDesStations)
                for i in 0..<8 {
                    let colonne = Double(i % 4), rang = Double(i / 4)
                    let station = CGRect(x: depart.x + colonne * (cote + ecart),
                                         y: depart.y + rang * (cote * HZMotif.hauteurDUneStation + ecart),
                                         width: cote, height: cote * HZMotif.hauteurDUneStation)
                    let opacite = HZMotif.opaciteDesStations + Double((i * 3) % 5) * HZMotif.variationDesStations
                    contexte.fill(Path(roundedRect: station, cornerRadius: cote * HZMotif.arrondiDesStations),
                                  with: .color(HZCouleur.blanc.opacity(opacite)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Les proportions des motifs, en parts de la tuile : le motif suit la taille de la tuile, de la
/// rangée horizontale à la grille.
enum HZMotif {
    // La route
    static let bordGauche = 0.40
    static let bordDroit = 0.90
    static let traitDeBord: CGFloat = 3
    static let marquage = 0.63
    static let largeurDuMarquage: CGFloat = 8
    static let pasDuMarquage = 0.19
    static let partDuTiret = 0.56
    static let arrondiDuTiret: CGFloat = 2
    // Le trail
    static let sommetX = 0.75
    static let sommetY = 0.25
    static let nombreDeCourbes = 10
    static let premiereCourbe = 0.08
    static let ecartDesCourbes = 0.067
    static let aplatissement = 1.3
    static let opaciteDeDepart = 0.55
    static let perteParCourbe = 0.04
    static let opaciteMinimale = 0.12
    static let traitDeCourbe: CGFloat = 1.5
    // Le triathlon
    static let nombreDeVagues = 3
    static let premiereVague = 0.28
    static let ecartDesVagues = 0.22
    static let demiVague = 0.085
    static let creux: CGFloat = 4
    static let opaciteDesVagues = 0.35
    static let traitDeVague: CGFloat = 2
    // HYROX
    static let coteDUneStation = 0.10
    static let ecartDesStations = 0.28
    static let hauteurDUneStation = 1.14
    static let margeDesStations: CGFloat = 14
    static let arrondiDesStations = 0.2
    static let opaciteDesStations = 0.14
    static let variationDesStations = 0.035
}
