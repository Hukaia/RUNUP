import SwiftUI

/// Un tracé qui se dessine du départ à l'arrivée, posé sur une image (deuxième passe). Les points
/// sont dans un carré unité (`AfficheDeSortie.traceNormalisee`) : le tracé garde ses proportions
/// et se centre dans la place qu'on lui donne.
struct TraceQuiSeDessine: View {
    let points: [CGPoint]
    @Environment(\.accessibilityReduceMotion) private var reduireLeMouvement
    @State private var avancee: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let (origine, cote) = HZAffiche.carreDuTrace(dans: geo.size)
            let chemin = Path { p in
                for (rang, point) in points.enumerated() {
                    let q = CGPoint(x: origine.x + point.x * cote, y: origine.y + point.y * cote)
                    if rang == 0 { p.move(to: q) } else { p.addLine(to: q) }
                }
            }
            ZStack {
                chemin.trim(from: 0, to: avancee)
                    .stroke(HZCouleur.noir, style: StrokeStyle(lineWidth: HZCiel.lisereSurLaPhoto,
                                                               lineCap: .round, lineJoin: .round))
                chemin.trim(from: 0, to: avancee)
                    .stroke(HZCouleur.accent, style: StrokeStyle(lineWidth: HZCiel.traitSurLaPhoto,
                                                                 lineCap: .round, lineJoin: .round))
            }
        }
        .padding(HZCiel.margeDuTraceSurLaPhoto)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduireLeMouvement else {
                avancee = 1
                return
            }
            withAnimation(HZCiel.dessinDuTrace) { avancee = 1 }
        }
    }
}
