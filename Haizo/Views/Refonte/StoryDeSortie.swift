import SwiftUI
import MapKit
import UIKit

/// LA STORY D'UNE SORTIE AVEC SON PLAN (chantier « plus stylée », 14 décembre 2026).
///
/// Charlotte, sur la maquette : « pour les cartes sorties je veux le tracé map aussi ». La carte de
/// partage n'avait que le tracé sur un fond transparent. Celle-ci est une story au format 9:16 : le
/// vrai plan Apple Plans en haut, le tracé à l'accent dessus, puis la feuille, blanche le jour, noire
/// la nuit, avec le chiffre en rose géant et trois mesures, comme la page d'une sortie dans l'app.
///
/// # LE DOMICILE NE SE VOIT PAS
///
/// Le plan montre où l'on a couru, donc souvent d'où l'on part. Le tracé est rogné comme pour une
/// publication (`RouteGeometry.trimmedForSharing`, trois cents mètres au départ et à l'arrivée), et le
/// cadre du plan se règle sur le tracé ROGNÉ : le point de départ n'est ni marqué ni au centre. Un
/// parcours trop court pour survivre au rognage n'a pas de story avec plan (l'app ne la propose pas).
///
/// Le plan est composé SUR LE TÉLÉPHONE (`MKMapSnapshotter`). Ses tuiles viennent d'Apple Plans,
/// comme celles de la carte de la page d'une sortie : Apple reçoit la zone du plan, jamais le tracé,
/// qui est dessiné ensuite, localement. La story ne quitte l'iPhone que si on la partage.
enum StoryDeSortie {
    /// Le tracé qui peut aller sur une story : rogné, et assez long pour être un parcours.
    static func traceAPartager(_ route: [RunRecord.RoutePoint]) -> [RunRecord.RoutePoint]? {
        RouteGeometry.shareablePayload(route)?.points
    }

    /// Le plan, avec le tracé dessiné dessus, à la taille du haut de la story. `nil` si le plan n'a
    /// pas pu être rendu (pas de réseau pour les tuiles, système occupé) : l'écran le dit.
    static func plan(de trace: [RunRecord.RoutePoint], taille: CGSize, sombre: Bool) async -> UIImage? {
        let points = trace.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
        guard points.count > 1, let cadre = HZHub.cadre(de: points) else { return nil }

        let options = MKMapSnapshotter.Options()
        options.region = cadre
        options.size = taille
        options.scale = HZResume.echelleDeRendu
        // Un plan discret, sans lieux ni relief : le tracé est le sujet, pas la ville.
        let configuration = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        configuration.pointOfInterestFilter = .excludingAll
        options.preferredConfiguration = configuration
        options.traitCollection = UITraitCollection(userInterfaceStyle: sombre ? .dark : .light)

        guard let instantane = try? await MKMapSnapshotter(options: options).start() else { return nil }

        let format = UIGraphicsImageRendererFormat()
        format.scale = HZResume.echelleDeRendu
        return UIGraphicsImageRenderer(size: taille, format: format).image { _ in
            instantane.image.draw(at: .zero)
            let chemin = UIBezierPath()
            for (rang, point) in points.enumerated() {
                let p = instantane.point(for: point)
                if rang == 0 { chemin.move(to: p) } else { chemin.addLine(to: p) }
            }
            chemin.lineJoinStyle = .round
            chemin.lineCapStyle = .round
            // Un liseré sous le trait, de la couleur du plan, pour que le rose se détache des rues.
            UIColor(sombre ? HZCouleur.noir : HZCouleur.blanc).setStroke()
            chemin.lineWidth = HZStory.traitDuLisere
            chemin.stroke()
            UIColor(HZCouleur.accent).setStroke()
            chemin.lineWidth = HZStory.traitDuTrace
            chemin.stroke()
        }
    }
}

/// La story elle-même : rendue hors écran par `ImageRenderer` à 360 × 640 points (1080 × 1920 pixels).
struct StoryDeSortieView: View {
    let run: RunRecord
    let plan: UIImage
    let sombre: Bool
    /// « Premier 10 km », « Record », ou le titre de la sortie.
    let titre: String

    private var fond: Color { sombre ? HZCouleur.noir : HZCouleur.blanc }
    private var encre: Color { sombre ? HZCouleur.blanc : HZCouleur.encre }
    private var secondaire: Color { sombre ? HZCouleur.secondaireSurSombre : HZCouleur.secondaireSurClair }

    var body: some View {
        ZStack(alignment: .top) {
            fond
            Image(uiImage: plan)
                .resizable()
                .scaledToFill()
                .frame(width: HZJournee.largeurDeLImage, height: HZStory.hauteurDuPlan)
                .clipped()
            HStack(spacing: HZJournee.entreLaMarqueEtLeMot) {
                AppMarkView(size: HZJournee.coteDeLaMarque, radius: HZJournee.rayonDeLaMarque)
                MotDeMarque(tuile: HZJournee.coteDeLaMarque).foregroundStyle(HZCouleur.encre)
            }
            .padding(HZStory.margeDeLaMarque)
            .background(HZCouleur.blanc, in: Capsule())
            .padding(HZStory.marge)
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: HZStory.entreLesLignes) {
                    Text(titre)
                        .hzTexte(.c17, .gras)
                        .foregroundStyle(encre)
                        .lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: HZEspace.entrePilules) {
                        Text(verbatim: String(format: "%.2f", locale: Locale.current, run.distanceKm))
                            .hzAffichage(.resume)
                            .hzVedette()
                            .lineLimit(1)
                            .minimumScaleFactor(HZResume.reductionDeLaDistance)
                        Text(verbatim: "km").hzTexte(.c20, .gras).foregroundStyle(encre)
                    }
                    HStack(alignment: .top, spacing: 0) {
                        mesure(run.rythmeEcrit, run.rythmeLibelle)
                        mesure(PaceModel.formatDuration(Double(run.durationSeconds)), String(localized: "Temps"))
                        if run.elevationGainM > 0 {
                            mesure("+\(run.elevationGainM) m", String(localized: "Dénivelé"))
                        }
                    }
                    .padding(.top, HZStory.auDessusDesMesures)
                }
                .padding(HZStory.marge)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fond, in: UnevenRoundedRectangle(topLeadingRadius: HZRayon.feuille,
                                                             topTrailingRadius: HZRayon.feuille,
                                                             style: .circular))
            }
        }
        .frame(width: HZJournee.largeurDeLImage, height: HZJournee.hauteurDeLImage)
    }

    private func mesure(_ valeur: String, _ libelle: String) -> some View {
        VStack(alignment: .leading, spacing: HZStory.entreValeurEtLibelle) {
            Text(verbatim: valeur)
                .hzAffichage(.record)
                .foregroundStyle(encre)
                .lineLimit(1)
                .minimumScaleFactor(HZStory.reductionDesMesures)
            Text(libelle)
                .hzTexte(.c13, .medium)
                .foregroundStyle(secondaire)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
