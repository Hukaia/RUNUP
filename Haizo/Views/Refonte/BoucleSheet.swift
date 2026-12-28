import SwiftUI
import MapKit

/// « CRÉER UNE BOUCLE » (28 décembre 2026) : une distance, une boucle depuis ta position par les
/// rues, « Une autre » pour changer d'orientation, et « Courir cette boucle » pour la suivre
/// guidée (voir `GuidageDItineraire`). La géométrie est dans `BoucleGeneree`, les rues viennent
/// d'Apple Plans (`GenerateurDeBoucle`).
struct BoucleSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var permission = LocationPermission()
    @State private var distance = BoucleGeneree.distanceParDefaut
    @State private var rangDuCap = 0
    @State private var boucle: GenerateurDeBoucle.Boucle?
    @State private var enCours = false
    @State private var echec: String?
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)

    var body: some View {
        HZFeuilleModale(titre: String(localized: "Créer une boucle")) {
            ScrollView {
                VStack(alignment: .leading, spacing: HZEspace.groupe) {
                    HZPhrase(texte: String(localized: "Une boucle qui part et revient où tu es, par les rues. Choisis la distance."),
                             titre: String(localized: "Depuis ta position"))
                    HStack(spacing: HZEspace.entrePilules) {
                        ForEach(BoucleGeneree.distancesProposees, id: \.self) { km in
                            HZFiltre(libelle: String(format: "%.0f km", locale: Locale.current, km),
                                     actif: distance == km, fond: .clair) {
                                distance = km
                                boucle = nil
                            }
                        }
                    }
                    carte
                    etat
                }
                .padding(.horizontal, HZEspace.marge)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { pied }
        }
        .task {
            permission.requestIfNeeded()
            permission.requestPosition()
        }
        .onChange(of: permission.isGranted) { _, accordee in
            if accordee { permission.requestPosition() }
        }
    }

    private var carte: some View {
        Map(position: $camera) {
            UserAnnotation()
            if let boucle {
                MapPolyline(coordinates: boucle.coordonnees)
                    .stroke(HZCouleur.accent, style: StrokeStyle(lineWidth: HZLive.traitDuTrace, lineCap: .round, lineJoin: .round))
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .frame(height: HZBoucle.hauteurDeLaCarte)
        .clipShape(RoundedRectangle(cornerRadius: HZBoucle.rayonDeLaCarte, style: .continuous))
        .accessibilityHidden(true)
    }

    @ViewBuilder private var etat: some View {
        if permission.isRefused {
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                Text(String(localized: "La localisation est refusée : active-la dans les Réglages pour partir d'où tu es."))
                    .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                    .foregroundStyle(HZCouleur.encre)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
        } else if permission.releveEchoue {
            Text(String(localized: "Ta position n'a pas pu être lue. Vérifie le signal, puis réessaie."))
                .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
        } else if let echec {
            Text(echec)
                .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
        } else if let boucle {
            Text(String(localized: "Boucle de \(String(format: "%.1f", locale: Locale.current, boucle.distanceKm)) km, départ et arrivée où tu es."))
                .hzTexte(.c15, .semi)
                .foregroundStyle(HZCouleur.encre)
        }
    }

    private var pied: some View {
        VStack(spacing: HZEspace.entrePilules) {
            if let boucle {
                HZBoutonPilule(libelle: String(localized: "Courir cette boucle"), dessin: .lecture,
                               etendu: true, cote: HZBoutonPilule.coteDeLecture) {
                    let trace = boucle.coordonnees.map { (lat: $0.latitude, lng: $0.longitude) }
                    dismiss()
                    appState.courirLItineraire(trace)
                }
                HZBoutonPilule(libelle: String(localized: "Une autre"), hauteur: .moyenne,
                               fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre, etendu: true) {
                    rangDuCap = (rangDuCap + 1) % BoucleGeneree.caps.count
                    Task { await generer() }
                }
            } else {
                HZBoutonPilule(libelle: enCours ? String(localized: "Tracé en cours…") : String(localized: "Tracer la boucle"),
                               etendu: true) {
                    Task { await generer() }
                }
                .disabled(enCours || permission.coordinate == nil)
                .opacity(enCours || permission.coordinate == nil ? HZHub.opaciteEteinte : HZHub.opaciteNormale)
            }
        }
        .padding(.horizontal, HZEspace.marge)
        .padding(.top, HZEspace.entreCommandes)
        .padding(.bottom, HZHub.basDeFeuille)
        .frame(maxWidth: .infinity)
        .background(HZCouleur.feuille)
    }

    private func generer() async {
        guard let depart = permission.coordinate, !enCours else { return }
        enCours = true
        echec = nil
        do {
            let resultat = try await GenerateurDeBoucle.boucle(depart: depart, distanceKm: distance,
                                                               cap: BoucleGeneree.caps[rangDuCap])
            boucle = resultat
            camera = .automatic
            Haptics.success()
        } catch {
            boucle = nil
            echec = String(localized: "Pas de boucle trouvée par ici. Essaie une autre distance, ou réessaie dans un instant.")
        }
        enCours = false
    }
}
