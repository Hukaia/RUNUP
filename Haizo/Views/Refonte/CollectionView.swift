import SwiftData
import SwiftUI

/// MA COLLECTION : toutes les affiches, la plus récente d'abord (chantier « la signature »).
///
/// Une affiche par sortie, numérotée par son rang dans l'historique : la première sortie est
/// la Nº 1. Toucher une affiche ouvre sa sortie, comme dans l'historique.
///
/// Les affiches se composent à l'affichage, pas à l'enregistrement : rien n'est stocké en plus,
/// et une sortie corrigée (distance, titre) a aussitôt l'affiche qui va avec. La grille est
/// paresseuse, donc seules les affiches à l'écran se composent.
struct CollectionView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \RunRecord.date) private var sorties: [RunRecord]
    @State private var sortieOuverte: RunRecord?
    /// L'affiche d'où la sortie se déploie. Voir `HZSourceDeZoom`.
    @Namespace private var zoom

    private var colonnes: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: HZAffiche.entreLesAffiches),
              count: HZAffiche.colonnesDeLaCollection)
    }

    var body: some View {
        HZPage {
            hautDePage
        } contenu: {
            feuille
        }
        .sheet(item: $sortieOuverte) { course in
            RecapView(historicalRun: course).hzFeuille(detents: [.large], gereSonBas: true)
                .hzDestinationDeZoom(Self.idDeZoom(course), dans: zoom)
        }
    }

    private var hautDePage: some View {
        VStack(alignment: .leading, spacing: 0) {
            HZCommandesDuHaut(retour: { appState.retour(parDefaut: .profile) }) { EmptyView() }
            Text(String(localized: "Ma collection"))
                .hzAffichage(.titreDEcran)
                .foregroundStyle(HZCouleur.blanc)
                .padding(.horizontal, HZEspace.margeDeTitre)
                .padding(.top, HZHub.sousLesCommandes)
            if !sorties.isEmpty {
                Text(resume)
                    .hzTexte(.c15, .semi)
                    .foregroundStyle(HZCouleur.secondaireSurSombre)
                    .padding(.horizontal, HZEspace.margeDeTitre)
            }
        }
    }

    /// « 84 affiches · 612 km courus depuis mars 2026 ».
    private var resume: String {
        let nombre = Pluriel.choisir(sorties.count,
                                     String(localized: "\(sorties.count) affiche"),
                                     String(localized: "\(sorties.count) affiches"))
        // À pied seulement, comme les totaux du profil : un vélo de quatre-vingts kilomètres
        // ferait mentir « 612 km » à côté d'affiches de course.
        let km = sorties.onFoot.reduce(0) { $0 + $1.distanceKm }
        guard km >= 1, let premiere = sorties.first?.date else { return nombre }
        let depuis = premiere.formatted(.dateTime.month(.wide).year())
        let kilometres = Int(km.rounded()).formatted(.number)
        return nombre + " · " + String(localized: "\(kilometres) km courus depuis \(depuis)")
    }

    private static func idDeZoom(_ course: RunRecord) -> String {
        "affiche|\(Int(course.date.timeIntervalSince1970))"
    }

    @ViewBuilder private var feuille: some View {
        if sorties.isEmpty {
            HZPhrase(texte: String(localized: "Chaque sortie devient une affiche, numérotée. Termine ta première sortie : elle sera la Nº 1."),
                     titre: String(localized: "Ta collection commence à ta première sortie"))
        } else {
            LazyVGrid(columns: colonnes, spacing: HZAffiche.entreLesAffiches) {
                ForEach(Array(sorties.enumerated().reversed()), id: \.element.persistentModelID) { rang, course in
                    Button {
                        sortieOuverte = course
                    } label: {
                        AfficheReduite(affiche: .de(course, numero: rang + 1), rayon: HZAffiche.rayonDansLaCollection)
                    }
                    .buttonStyle(HZStyleDAppui())
                    .hzSourceDeZoom(Self.idDeZoom(course), dans: zoom)
                }
            }
        }
    }
}
