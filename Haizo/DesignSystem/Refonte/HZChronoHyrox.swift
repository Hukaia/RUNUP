import SwiftUI

/// LE PANNEAU DU CHRONO HYROX, sur l'écran de course (28 décembre 2026, maquette validée par
/// Charlotte). Il prend la place de l'allure : la barre des étapes, le chrono de l'étape en cours
/// face à sa cible, et UN geste à la fois, en gros — on le touche avec des gants, essoufflée.
///
/// Les couleurs : le blanc pour la course, l'orange de HYROX (celui des tuiles de course,
/// `HZDiscipline.hyrox`) pour les stations, un orange clair pour la Roxzone, l'accent pour l'étape
/// en cours dans la barre. Le blanc sur l'orange tient 4,5:1 (voir `HZDiscipline`) ; l'orange clair
/// sur le noir, 8,4:1.
enum HZChronoHyrox {
    static let orange = HZDiscipline.hyrox.fond
    static let orangeClair = Color(hex: 0xF08A5D)
    /// Une station pas encore faite, dans la barre : l'orange presque éteint.
    static let stationEteinte = Color(hex: 0x3A2418)
    static let entreLesBlocs: CGFloat = 14
    static let sousLaBarre: CGFloat = 8
    static let sousLeChrono: CGFloat = 6
    static let entreLesBoutons: CGFloat = 10
    /// La colonne des écarts, dans le bilan : assez large pour « +12:34 ».
    static let colonneDEcart: CGFloat = 60
    static let entreLesLignes: CGFloat = 8
}

/// La barre des étapes : une par course et une par station. La Roxzone et le repos n'ont pas la
/// leur : la Roxzone allume la station qu'elle précède, en orange clair.
struct HZEtapesHyrox: View {
    let etapes: [ChronoHyrox.Etape]
    let rang: Int

    var body: some View {
        let visibles = etapes.indices.filter { etapes[$0].genre == .course || etapes[$0].genre == .station }
        HStack(spacing: HZLive.entreLesBarres) {
            ForEach(visibles, id: \.self) { i in
                Capsule()
                    .fill(couleur(i))
                    .frame(height: HZLive.hauteurDesBarres)
            }
        }
        .accessibilityHidden(true)
    }

    private func couleur(_ i: Int) -> Color {
        let station = etapes[i].genre == .station
        if i < rang { return station ? HZChronoHyrox.orange : HZCouleur.blanc }
        if i == rang { return HZCouleur.accent }
        // En Roxzone (`rang` pointe la Roxzone), la station qui suit s'allume déjà.
        if station, i == rang + 1, etapes.indices.contains(rang), etapes[rang].genre == .roxzone {
            return HZChronoHyrox.orangeClair
        }
        return station ? HZChronoHyrox.stationEteinte : HZCouleur.filetSombre
    }
}

/// Le panneau : où on en est, le chrono de l'étape, le geste à faire.
struct HZPanneauHyrox: View {
    let suivi: SuiviHyrox
    let ecoule: Double
    let distanceKm: Double
    let kilometreFait: () -> Void
    let commencer: () -> Void
    let allerSuivant: () -> Void
    let finir: () -> Void
    let passerLeRepos: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: HZChronoHyrox.entreLesBlocs) {
            VStack(alignment: .leading, spacing: HZChronoHyrox.sousLaBarre) {
                HZEtapesHyrox(etapes: suivi.chrono.etapes, rang: suivi.rang)
                HStack {
                    Text(String(localized: "Tour \(suivi.tour) sur \(suivi.chrono.tours)"))
                    Spacer(minLength: 0)
                    Text(String(localized: "\(TimeFormat.horloge(ecoule)) au total"))
                        .monospacedDigit()
                }
                .hzTexte(.c13, .semi)
                .foregroundStyle(HZCouleur.secondaireSurSombre)
            }
            if let etape = suivi.etapeEnCours {
                chrono(etape)
                gestes(etape)
            } else {
                VStack(alignment: .leading, spacing: HZChronoHyrox.sousLeChrono) {
                    Text("Séance finie")
                        .hzTexte(.c20, .gras)
                    Text("Arrête le chrono pour voir ton bilan, étape par étape.")
                        .hzTexte(.c15, .semi)
                        .foregroundStyle(HZCouleur.secondaireSurSombre)
                }
            }
        }
        .foregroundStyle(HZCouleur.blanc)
    }

    private func surtitre(_ e: ChronoHyrox.Etape) -> String {
        switch e.genre {
        case .course: return "\(e.libelle) · \(e.detail)"
        case .roxzone: return String(localized: "Roxzone · puis \(e.detail)")
        case .station: return "\(e.libelle) · \(e.detail)"
        case .repos: return "\(e.libelle) · \(e.detail)"
        }
    }

    private func sousLigne(_ e: ChronoHyrox.Etape) -> String? {
        switch e.genre {
        case .course:
            return suivi.metresRestants(distanceKm: distanceKm).map { String(localized: "Il reste \($0) m") }
        case .roxzone:
            return String(localized: "Pose-toi à la station, respire. Son chrono part quand tu touches le bouton.")
        case .station:
            return e.allers.map { String(localized: "Aller \(suivi.allerEnCours) sur \($0)") }
        case .repos:
            return String(localized: "La course suivante part toute seule à la fin du repos.")
        }
    }

    private func chrono(_ e: ChronoHyrox.Etape) -> some View {
        // Le repos se compte à rebours : on veut savoir ce qui reste, pas ce qui est passé.
        let secondes = suivi.reposRestant(a: ecoule) ?? suivi.secondesDeLEtape(a: ecoule)
        let temps = TimeFormat.horloge(Double(secondes))
        return VStack(alignment: .leading, spacing: HZChronoHyrox.sousLeChrono) {
            Text(verbatim: surtitre(e))
                .hzTexte(.c15, .semi)
                .foregroundStyle(e.genre == .roxzone || e.genre == .station
                                 ? HZChronoHyrox.orangeClair : HZCouleur.secondaireSurSombre)
                .lineLimit(1)
            HStack(alignment: .bottom) {
                Text(verbatim: temps)
                    .hzAffichage(.direct)
                    .foregroundStyle(e.genre == .roxzone ? HZChronoHyrox.orangeClair : HZCouleur.blanc)
                    .lineLimit(1)
                    .minimumScaleFactor(HZLive.reductionDeLAllure)
                    .monospacedDigit()
                Spacer(minLength: 0)
                if let cible = e.cibleSecondes {
                    VStack(alignment: .trailing, spacing: HZLive.entreCibleEtValeur) {
                        Text("Cible")
                            .hzTexte(.c13, .semi)
                            .foregroundStyle(HZCouleur.secondaireSurSombre)
                        Text(verbatim: TimeFormat.horloge(Double(cible)))
                            .hzAffichage(.chiffreDeLigne)
                    }
                    .padding(.bottom, HZLive.sousLaCible)
                }
            }
            if let ligne = sousLigne(e) {
                // Un PARAGRAPHE : la consigne de la Roxzone tient sur deux lignes, et `hzTexte` (une
                // ligne) la coupait à « Son chrono part quand tu… » (captures du 28 décembre).
                Text(verbatim: ligne)
                    .hzParagraphe(.c15, .semi, interligne: HZLive.interligne)
                    .foregroundStyle(HZCouleur.secondaireSurSombre)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder private func gestes(_ e: ChronoHyrox.Etape) -> some View {
        switch e.genre {
        case .course:
            // Le GPS ferme le kilomètre ; le bouton sert en salle, sur un tapis, ou quand il se trompe.
            HZBoutonPilule(libelle: e.metres == 1000 ? String(localized: "Kilomètre fait")
                                                     : String(localized: "Course faite"),
                           hauteur: .moyenne,
                           fond: HZCouleur.surfaceSombre, couleur: HZCouleur.blanc,
                           etendu: true, action: kilometreFait)
                .accessibilityIdentifier("hyrox.kilometre")
        case .roxzone:
            HZBoutonPilule(libelle: String(localized: "Je commence la station"), hauteur: .grande,
                           fond: HZCouleur.blanc, couleur: HZCouleur.encreFixe,
                           etendu: true, action: commencer)
                .accessibilityIdentifier("hyrox.commencer")
        case .repos:
            HZBoutonPilule(libelle: String(localized: "Passer le repos"), hauteur: .moyenne,
                           fond: HZCouleur.surfaceSombre, couleur: HZCouleur.blanc,
                           etendu: true, action: passerLeRepos)
                .accessibilityIdentifier("hyrox.repos")
        case .station:
            VStack(spacing: HZChronoHyrox.entreLesBoutons) {
                if let allers = e.allers, suivi.allerEnCours < allers {
                    HZBoutonPilule(libelle: String(localized: "Aller suivant"), hauteur: .moyenne,
                                   fond: HZCouleur.surfaceSombre, couleur: HZCouleur.blanc,
                                   etendu: true, action: allerSuivant)
                }
                HZBoutonPilule(libelle: String(localized: "Station finie"), hauteur: .grande,
                               fond: HZChronoHyrox.orange, couleur: HZCouleur.blanc,
                               etendu: true, action: finir)
                    .accessibilityIdentifier("hyrox.finir")
            }
        }
    }
}
