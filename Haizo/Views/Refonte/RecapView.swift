import SwiftUI
import UIKit
import PhotosUI
import SwiftData
import CoreLocation

/// LE RÉSUMÉ DE LA SORTIE, refait d'après le canvas « Résumé » : la carte du tracé en haut avec trois
/// commandes, et la feuille blanche dessous : la date, la distance en très grand, le titre, deux
/// tuiles, la phrase du record, puis « Partager » et « Détail ».
///
/// C'est aussi l'entrée de la mécanique du plan adaptatif : donner son ressenti recalcule la séance
/// suivante. Le canvas n'a pas ce bouton ; il reste, en accent et pleine largeur, au-dessus de
/// « Partager » : c'est l'action qui compte de l'écran, et sa seule grande surface d'accent. Tout ce
/// que l'écran faisait reste :
/// les splits, le profil d'élévation, la carte à partager et ses styles, la vidéo, l'export GPX, la
/// publication de l'itinéraire. Ce qui change est ce qu'on voit, pas ce qu'on calcule.
struct RecapView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \RunRecord.date) private var allRuns: [RunRecord]
    /// Set when opened from History to browse an old run: nil for the normal just-finished flow, which
    /// reads `appState.lastRun` instead. Le ressenti ne s'applique qu'au palier de difficulté de la
    /// semaine EN COURS (voir `DebriefSheet`/`AdaptivePlanEngine.tierDelta`) : redonner le sien sur une
    /// course d'une semaine passée fausserait en silence l'adaptation de celle-ci. Le bouton est donc
    /// masqué dès que cette valeur est posée.
    var historicalRun: RunRecord? = nil
    /// Un envoi sur Strava en cours depuis cet écran.
    @State private var envoiStravaEnCours = false
    @State private var showDebrief = false
    @State private var fermetureSansRessenti = false
    /// Le tracé en grand. Voir `RouteZoomView` : la carte du fond est inerte par nécessité, et c'est
    /// cette feuille-là qui la rend manipulable sans disputer le défilement.
    @State private var tracePleinEcran = false
    /// La carte de partage (le tracé et trois chiffres sur fond transparent, voir `RunShareCardView`),
    /// rendue hors écran une fois peu après l'apparition : une feuille de partage veut un objet prêt.
    @State private var shareImage: Image?
    @State private var shareRenderFailed = false
    /// Fait balayer les barres des splits l'une après l'autre : posé à l'apparition.
    @State private var splitsRevealed = false
    /// La couleur du texte de la carte de partage, rendue à nouveau sur-le-champ quand on en touche une.
    /// L'affiche numérotée d'abord (chantier « la signature ») ; la story avec le plan juste après
    /// (chantier « plus stylée »), et l'autocollant transparent.
    @State private var shareTextColor: ShareCardTextColor = .affiche
    @State private var showPublishRoute = false
    /// La photo choisie dans la photothèque, le temps de la charger. Voir `RunRecord.photo`.
    @State private var photoChoisie: PhotosPickerItem?
    /// La photo de la sortie, décodée une fois. Voir `carte(_:)`.
    @State private var photoDeLaSortie: UIImage?
    /// Les courses de la marche suivante, après un palier franchi. Voir `PalierDeDistance`.
    @State private var coursesDeLaSuite: [RaceEvent] = []
    /// Le moment fêté à l'arrivée sur l'écran (un palier, un record), le temps de la fête.
    @State private var fete: (titre: String, sousTitre: String?)?

    // MARK: La vidéo de la course
    //
    /// Le fichier fabriqué, quand il l'est. Un fichier temporaire : la feuille de partage le recopie
    /// où il faut.
    @State private var videoURL: URL?
    @State private var videoAvancement: Double = 0
    /// Gardée pour pouvoir l'ANNULER en quittant l'écran : trois cent soixante rasterisations
    /// continueraient sinon à tourner derrière un écran que personne ne regarde plus.
    @State private var videoEnCours: Task<Void, Never>?

    private var run: RunRecord? { historicalRun ?? appState.lastRun }
    private var isHistorical: Bool { historicalRun != nil }

    /// Closes back to wherever this was opened from: a sheet over History just dismisses, while the
    /// just-finished flow (presented via `appState.go(.recap)`, not a sheet) has nothing to dismiss and
    /// needs the tab switched back to Home instead.
    private func closeRecap() {
        if isHistorical {
            dismiss()
        } else if run?.debriefedAt == nil {
            // FERMER SANS RESSENTI N'EST PAS ANODIN, ET RIEN NE LE DISAIT. La sortie est
            // enregistrée, mais ses XP, la série et la publication au club ne partent qu'au
            // ressenti (`DebriefSheet.valider`). La croix ramenait à l'accueil sans un mot, et le
            // rattrapage, dans l'historique, ne dure que jusqu'à la fin de la semaine.
            fermetureSansRessenti = true
        } else {
            appState.go(.home)
        }
    }

    /// A genuine personal record vs every OTHER real run on file — pace (2 km+ runs only, same
    /// honest floor `StatsView.bestRecentPerformance` uses so a short jog can't "beat" a real
    /// long run's pace by comparison quirk) or raw distance. Never true against an empty history:
    /// there's nothing to have beaten yet, so a first-ever run is just a first run, not a record.
    private func isPersonalRecord(_ run: RunRecord) -> Bool {
        // Dans la MÊME discipline : à 25 km/h, la première sortie vélo battrait d'un coup le
        // record d'allure et celui de distance, et aucune course ne les reprendrait jamais.
        let priorRuns = allRuns.only(run.discipline).filter { $0 !== run }
        let priorBestPace = priorRuns.filter { $0.distanceKm >= HZResume.distanceMinimaleDUnRecord }.compactMap { PaceModel.parseSecPerKm($0.avgPace) }.min()
        let priorBestDistance = priorRuns.map(\.distanceKm).max() ?? 0
        var isPaceRecord = false
        if run.distanceKm >= HZResume.distanceMinimaleDUnRecord, let pace = PaceModel.parseSecPerKm(run.avgPace), let priorBestPace {
            isPaceRecord = pace < priorBestPace
        }
        let isDistanceRecord = run.distanceKm > 0 && priorBestDistance > 0 && run.distanceKm > priorBestDistance
        // Un meilleur effort battu (le 5 km le plus rapide jamais couru, même au milieu d'un
        // 12 km) est un record personnel au sens où tout coureur l'entend.
        let isEffortRecord = exploits(de: run).values.contains(.record)
        return isPaceRecord || isDistanceRecord || isEffortRecord
    }

    /// Ce que la sortie bat, distance par distance, face aux sorties d'avant. Voir `MeilleursEfforts`.
    private func exploits(de run: RunRecord) -> [DistanceDEffort: MeilleursEfforts.Exploit] {
        guard let efforts = run.effortsConnus else { return [:] }
        let autres = allRuns.filter { $0 !== run }.avecEfforts
        return MeilleursEfforts.exploits(de: (date: run.date, efforts: efforts), parmi: autres)
    }

    /// A best time on a familiar loop, even when it's nowhere near an all-time PR — "same route"
    /// is a real (if approximate) match: starts within 150 m of each other and total distance
    /// within 15%, both GPS facts, not a guess about which streets were actually run.
    private func isRoutePersonalRecord(_ run: RunRecord) -> Bool {
        guard let first = run.route.first, run.distanceKm >= 1, let pace = PaceModel.parseSecPerKm(run.avgPace) else { return false }
        let startLocation = CLLocation(latitude: first.lat, longitude: first.lng)
        // Dans la même discipline : une sortie vélo partie du même trottoir, sur une distance
        // voisine, passerait le test de « même itinéraire » et raflerait le record à 25 km/h —
        // qu'aucune course ne reprendrait jamais.
        let similarRuns = allRuns.only(run.discipline).filter { other in
            guard other !== run, let otherFirst = other.route.first, other.distanceKm > 0 else { return false }
            let start = CLLocation(latitude: otherFirst.lat, longitude: otherFirst.lng)
            guard startLocation.distance(from: start) < HZResume.rayonDuMemeDepart else { return false }
            let ratio = other.distanceKm / run.distanceKm
            return ratio > HZResume.rapportMinimal && ratio < HZResume.rapportMaximal
        }
        guard let priorBestPace = similarRuns.compactMap({ PaceModel.parseSecPerKm($0.avgPace) }).min() else { return false }
        return pace < priorBestPace
    }

    /// Le premier 5 km, 10 km, semi ou marathon que cette sortie vient de courir, s'il y en a un.
    private func palier(de run: RunRecord) -> PalierDeDistance? {
        PalierDeDistance.franchi(par: run, parmi: allRuns)
    }

    private enum RecordKind { case overall, route }
    private func recordKind(for run: RunRecord) -> RecordKind? {
        if isPersonalRecord(run) { return .overall }
        if isRoutePersonalRecord(run) { return .route }
        return nil
    }

    // MARK: - La page

    var body: some View {
        if let run {
            ScrollView {
                VStack(alignment: .leading, spacing: -HZRayon.feuille) {
                    carte(run)
                    feuille(run)
                }
            }
            .scrollIndicators(.hidden)
            .background(HZCouleur.feuille)
            .ignoresSafeArea(edges: .top)
            .statusBarHidden()
            .sheet(isPresented: $showPublishRoute) {
                PublishRouteSheet(run: run)
                    .hzFeuille(detents: [.large], gereSonBas: true)
            }
            .sheet(isPresented: $showDebrief) {
                DebriefSheet(run: run)
                    .hzFeuille(detents: [.medium, .large], gereSonBas: true)
            }
            .confirmationDialog("Fermer sans donner ton ressenti ?", isPresented: $fermetureSansRessenti,
                                titleVisibility: .visible) {
                Button("Donner mon ressenti") { showDebrief = true }
                Button("Fermer quand même") { appState.go(.home) }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("Ta sortie est enregistrée. Tes XP, ta série et la publication au club attendent ton ressenti : tu peux encore le donner depuis l'historique, jusqu'à dimanche.")
            }
            // UN ÉCRAN ENTIER, ET PAS UNE FEUILLE. Une feuille se referme en la tirant vers le bas, et
            // c'est exactement le geste qu'on fait pour déplacer une carte : les deux se disputeraient
            // le même glissement, et tirer la carte vers le bas refermerait l'écran qu'on vient d'ouvrir.
            .fullScreenCover(isPresented: $tracePleinEcran) {
                RouteZoomView(run: run)
            }
            .onAppear {
                // Une sortie relue depuis l'historique avant que le lancement ait calculé ses
                // efforts : ils le sont ici, hors du dessin.
                run.effortsAJour()
                splitsRevealed = true
                if palier(de: run) != nil || recordKind(for: run) != nil { Haptics.success() }
                feterSiBesoin(run)
                guard shareImage == nil else { return }
                // `ImageRenderer` vit sur l'acteur principal : le rendu ne peut pas en sortir, mais il
                // n'a pas à tourner pendant la transition d'entrée, quand il faisait saccader l'écran à
                // la fin de chaque course.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(HZResume.attenteAvantLeRendu))
                    renderShareCard(for: run)
                }
            }
            // `ImageRenderer` vit sur l'acteur principal : trois cent soixante rasterisations feraient
            // dix secondes d'écran qui répond mal, pour un fichier que personne n'attend. Le rendu sait
            // s'annuler (voir `RunVideoRenderer`), il suffisait de le lui demander.
            .onDisappear { videoEnCours?.cancel() }
            .task(id: run.date) { await chargerLaSuite(apres: run) }
            .overlay {
                if let fete {
                    HZFete(titre: fete.titre, sousTitre: fete.sousTitre) { self.fete = nil }
                }
            }
        } else {
            Color.clear.onAppear { closeRecap() }
        }
    }

    // MARK: - La carte, avec ses trois commandes

    private func carte(_ run: RunRecord) -> some View {
        ZStack(alignment: .top) {
            HZCouleur.surfaceClaire
            if run.photo != nil, let image = photoDeLaSortie {
                // LA PHOTO DE LA SORTIE remplace la carte, et le tracé se dessine dessus.
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .accessibilityLabel(String(localized: "Photo de la sortie"))
                if !run.route.isEmpty {
                    TraceQuiSeDessine(points: AfficheDeSortie.traceNormalisee(run.route.map { (lat: $0.lat, lng: $0.lng) }))
                        .padding(.top, HZEspace.haut)
                }
            } else if !run.route.isEmpty {
                RunRouteMapView(route: run.route)
            } else {
                // Pas de GPS derrière cette sortie (saisie à la main, « marquer comme faite ») : une forme
                // décorative plutôt qu'une carte vide.
                Canvas { context, size in
                    var path = Path()
                    path.move(to: CGPoint(x: size.width * HZResume.departX, y: size.height * HZResume.departY))
                    path.addCurve(
                        to: CGPoint(x: size.width * HZResume.arriveeX, y: size.height * HZResume.arriveeY),
                        control1: CGPoint(x: size.width * HZResume.controleUnX, y: size.height * HZResume.controleUnY),
                        control2: CGPoint(x: size.width * HZResume.controleDeuxX, y: size.height * HZResume.controleDeuxY)
                    )
                    context.stroke(path, with: .color(HZCouleur.accent),
                                   style: StrokeStyle(lineWidth: HZLive.traitDuTrace, lineCap: .round))
                }
            }
            HStack {
                HZBoutonRond(dessin: .fermer, nom: String(localized: "Fermer"), diametre: .outil,
                             fond: HZCouleur.noir) { closeRecap() }
                Spacer(minLength: 0)
                Text("Sortie terminée")
                    .hzTexte(.c14, .gras)
                    .foregroundStyle(HZCouleur.blanc)
                    .padding(.horizontal, HZEspace.groupe)
                    .frame(height: HZDiametre.outil.rawValue)
                    .background(HZCouleur.noir, in: Capsule())
                Spacer(minLength: 0)
                if !run.route.isEmpty {
                    Button { tracePleinEcran = true } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(HZPolice.texte(.c14, .gras))
                            .foregroundStyle(HZCouleur.blanc)
                            .frame(width: HZDiametre.outil.rawValue, height: HZDiametre.outil.rawValue)
                            .background(HZCouleur.noir, in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Agrandir le tracé"))
                } else {
                    // Rien à agrandir : une place vide garde le titre au centre.
                    Color.clear.frame(width: HZDiametre.outil.rawValue, height: HZDiametre.outil.rawValue)
                }
            }
            .padding(.top, HZEspace.haut)
            .padding(.horizontal, HZEspace.marge)
        }
        .frame(maxWidth: .infinity)
        .frame(height: HZResume.carte)
        .clipped()
        // Décodée une fois par photo, pas à chaque évaluation du corps (la vidéo en cours, les
        // splits qui balaient le réévaluent sans cesse) : un JPEG de 1 800 pixels à redécoder.
        .task(id: run.photo?.count) {
            photoDeLaSortie = run.photo.flatMap { UIImage(data: $0) }
        }
    }

    // MARK: - La feuille

    private func feuille(_ run: RunRecord) -> some View {
        HZFeuille(retrait: .ample) {
            Text(dateDeLaSortie(run))
                .hzTexte(.c15, .semi)
                .foregroundStyle(HZCouleur.secondaireSurClair)
            HStack(alignment: .firstTextBaseline, spacing: HZEspace.entreCommandes) {
                HZNombreQuiDefile(cible: run.distanceKm) { String(format: "%.2f", locale: Locale.current, $0) }
                    .hzAffichage(.resume)
                    .hzVedette()
                    .lineLimit(1)
                    .minimumScaleFactor(HZResume.reductionDeLaDistance)
                    .padding(.leading, -HZResume.debordDeLaDistance)
                Text(verbatim: "km").hzTexte(.c20, .gras)
            }
            .padding(.top, HZResume.sousLaDate)
            Text(verbatim: run.titreAffiche)
                .hzTexte(.c20, .gras)
                .padding(.top, HZResume.sousLaDistance)

            mesures(run)
                .padding(.top, HZResume.sousLeTitre)

            // La note de réalisation : seulement pour une séance de course suivie au GPS du
            // téléphone, avec une allure cible. Ailleurs, rien, plutôt qu'une note sans mesure.
            if let realisation = run.realisation {
                carteDeRealisation(realisation)
                    .padding(.top, HZEspace.entreTuiles)
            }

            // UNE SÉANCE HYROX SUIVIE AU CHRONO : chaque étape face à sa cible (voir `BilanHyrox`).
            if let etapes = run.etapesHyrox, !etapes.isEmpty {
                carteHyrox(BilanHyrox(etapes: etapes),
                           // Ce que le plan en fera ne se dit que pour une séance de cette semaine :
                           // relue des semaines plus tard, la promesse serait périmée.
                           promettre: AdaptivePlanEngine.currentWeekRange().contains(run.date))
                    .padding(.top, HZEspace.entreTuiles)
            }

            // Un palier dit plus qu'un record : un premier 10 km EST un record de distance, et
            // « Ton premier 10 km ! » le dit mieux que « Nouveau record personnel ! ».
            if let palier = palier(de: run) {
                palierFranchi(palier)
                    .padding(.top, HZEspace.entreTuiles)
            } else if let kind = recordKind(for: run) {
                recordBanner(kind)
                    .padding(.top, HZEspace.entreTuiles)
            }

            // Qui a encouragé pendant la sortie (la course en direct). Vide sans « Montrer quand je
            // cours », et la ligne n'existe alors pas. Elle peut apparaître une seconde après
            // l'écran : la liste arrive du serveur à l'arrivée, et le relevé est observé.
            if !run.encouragements.isEmpty {
                encouragementsRecus(run.encouragements)
                    .padding(.top, HZEspace.entreTuiles)
            }

            actions(run)
                .padding(.top, HZEspace.groupe)

            // LE CARNET D'UNE SÉANCE DE FORCE : les exercices, leurs séries, et la carte des muscles.
            if !run.seriesNotees.isEmpty {
                carnetDeLaSeance(run.seriesNotees)
            }

            // LES MEILLEURS EFFORTS DE LA SORTIE : chaque distance couverte, son temps, et ce qu'il
            // bat. Seulement pour la course sur route (voir `MeilleursEfforts`).
            if let efforts = run.effortsConnus {
                carteDesEfforts(efforts, exploits: exploits(de: run), date: run.date)
            }

            // Seulement quand de vrais temps par km existent : une saisie à la main ou une sortie GPS de
            // moins d'un kilomètre n'en a pas, et `buildRunRecord` n'en fabrique plus.
            if !run.splits.isEmpty {
                HZTitreDeSection(titre: String(localized: "Splits par km"))
                    .padding(.top, HZEspace.entreSections)
                HZSplits(splits: run.splits, revealed: splitsRevealed, reduceMotion: reduceMotion)
                    .padding(.top, HZEspace.sousUnTitre)
            }

            if ElevationProfileView.hasData(run.route) {
                HZTitreDeSection(titre: String(localized: "Profil d'élévation"))
                    .padding(.top, HZEspace.entreSections)
                elevationCard(run)
                    .padding(.top, HZEspace.sousUnTitre)
            }

            partage(run)
                .padding(.top, HZEspace.entreSections)
        }
        .padding(.bottom, HZResume.basDePage)
    }

    private func dateDeLaSortie(_ run: RunRecord) -> String {
        // Capitale de début de phrase, posée par le format de la date : elle suit la langue.
        run.date.formatted(Date.FormatStyle(capitalizationContext: .beginningOfSentence)
            .weekday(.wide).day().month(.wide))
    }

    /// Toutes les mesures de la sortie dans UNE carte : allure et durée en grand, puis ce qui les complète
    /// sur une seconde rangée, séparées par un filet. Cinq boîtes de tailles différentes faisaient brouillon.
    private func mesures(_ run: RunRecord) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                cellule(run.discipline.seLitEnAllure ? String(localized: "Allure moyenne")
                                                      : String(localized: "Vitesse moyenne"),
                        run.rythmeEcrit, grande: true)
                filetVertical
                cellule(String(localized: "Durée"), PaceModel.formatDuration(Double(run.durationSeconds)), grande: true)
            }
            filetHorizontal
            HStack(spacing: 0) {
                cellule(String(localized: "FC moy."), run.avgHeartRate > 0 ? "\(run.avgHeartRate)" : "—", grande: false)
                filetVertical
                cellule("kcal", "\(run.kcal)", grande: false)
                filetVertical
                cellule("D+ (m)", run.elevationGainM > 0 ? "+\(run.elevationGainM)" : "—", grande: false)
            }
        }
        .background(HZCouleur.surfaceClaire, in: RoundedRectangle(cornerRadius: HZRayon.groupe, style: .circular))
        .opacity(splitsRevealed ? HZResume.opacitePleine : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: HZResume.dureeDEntree), value: splitsRevealed)
    }

    private func cellule(_ libelle: String, _ valeur: String, grande: Bool) -> some View {
        VStack(alignment: .leading, spacing: HZLive.entreCibleEtValeur) {
            Text(libelle)
                .hzTexte(.c13, .semi)
                .foregroundStyle(HZCouleur.secondaireSurClair)
            Text(verbatim: valeur)
                .hzAffichage(grande ? .mesure : .chiffreDeLigne)
                .lineLimit(1)
                .minimumScaleFactor(HZLive.reductionDeLAllure)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, HZEspace.groupe)
        .padding(.vertical, HZEspace.tuile)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(libelle), \(valeur)")
    }

    private var filetHorizontal: some View {
        Rectangle().fill(HZCouleur.filetGroupe)
            .frame(height: HZMesuresDeLigne.filet)
    }

    private var filetVertical: some View {
        Rectangle().fill(HZCouleur.filetGroupe)
            .frame(width: HZMesuresDeLigne.filet)
            .padding(.vertical, HZEspace.tuile)
    }

    /// LA NOTE DE RÉALISATION (27 décembre 2026) : le mot de la bande et le pourcentage, la jauge à
    /// l'accent, puis le détail en clair et la fourchette sur laquelle tout a été jugé. La règle est
    /// en tête de `Realisation` ; l'écran ne calcule rien.
    private func carteDeRealisation(_ r: Realisation) -> some View {
        HZPlaque {
            HStack(alignment: .firstTextBaseline, spacing: HZEspace.entreCommandes) {
                VStack(alignment: .leading, spacing: HZEspace.entrePilules) {
                    Text("Réalisation de la séance")
                        .hzTexte(.c13, .semi)
                        .foregroundStyle(HZCouleur.secondaireSurClair)
                    Text(verbatim: r.libelleDuNiveau)
                        .hzTexte(.c20, .gras)
                        .foregroundStyle(HZCouleur.encre)
                }
                Spacer(minLength: 0)
                Text(Double(r.note) / HZHub.centPourcent, format: .percent.precision(.fractionLength(0)))
                    .hzAffichage(.mesure)
                    .foregroundStyle(HZCouleur.encre)
                    .lineLimit(1)
            }
            HZJauge(fraction: Double(r.note) / HZHub.centPourcent, couleur: HZCouleur.accent)
            VStack(alignment: .leading, spacing: HZEspace.entrePilules) {
                ForEach(r.lignesDuDetail, id: \.self) { ligne in
                    Text(verbatim: ligne)
                        .hzTexte(.c14, .medium)
                        .foregroundStyle(HZCouleur.encre)
                }
                Text(verbatim: r.libelleDeLaFourchette)
                    .hzTexte(.c14, .medium)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// LE BILAN D'UNE SÉANCE HYROX (28 décembre 2026) : la note quand la séance avait des cibles,
    /// le tableau des étapes, et ce qui a coûté le plus de temps. L'écran ne calcule rien : tout
    /// vient de `BilanHyrox`.
    private func carteHyrox(_ b: BilanHyrox, promettre: Bool) -> some View {
        VStack(spacing: HZEspace.entreTuiles) {
            if let note = b.note, let niveau = b.niveau {
                HZPlaque {
                    HStack(alignment: .firstTextBaseline, spacing: HZEspace.entreCommandes) {
                        VStack(alignment: .leading, spacing: HZEspace.entrePilules) {
                            Text("Réalisation de la séance")
                                .hzTexte(.c13, .semi)
                                .foregroundStyle(HZCouleur.secondaireSurClair)
                            Text(verbatim: Realisation.libelle(niveau))
                                .hzTexte(.c20, .gras)
                                .foregroundStyle(HZCouleur.encre)
                        }
                        Spacer(minLength: 0)
                        Text(Double(note) / HZHub.centPourcent, format: .percent.precision(.fractionLength(0)))
                            .hzAffichage(.mesure)
                            .foregroundStyle(HZCouleur.encre)
                            .lineLimit(1)
                    }
                    HZJauge(fraction: Double(note) / HZHub.centPourcent, couleur: HZCouleur.accent)
                }
                .accessibilityElement(children: .combine)
            }
            HZPlaque {
                VStack(spacing: HZChronoHyrox.entreLesLignes) {
                    HStack {
                        Text("Étape")
                        Spacer(minLength: 0)
                        Text("Temps")
                        Text("Écart")
                            .frame(minWidth: HZChronoHyrox.colonneDEcart, alignment: .trailing)
                    }
                    .hzTexte(.c13, .semi)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    ForEach(Array(b.lignes.enumerated()), id: \.offset) { _, ligne in
                        HStack(alignment: .firstTextBaseline) {
                            Text(verbatim: ligne.libelle)
                                .hzTexte(.c14, .medium)
                                .foregroundStyle(HZCouleur.encre)
                            Spacer(minLength: 0)
                            Text(verbatim: ligne.secondes.map { TimeFormat.horloge(Double($0)) }
                                 ?? String(localized: "pas faite"))
                                .hzTexte(.c14, .gras, tabulaire: true)
                                .foregroundStyle(ligne.secondes == nil ? HZCouleur.secondaireSurClair : HZCouleur.encre)
                            Text(verbatim: ligne.ecart.map(BilanHyrox.ecartLisible) ?? "")
                                .hzTexte(.c14, .semi, tabulaire: true)
                                .foregroundStyle(HZCouleur.secondaireSurClair)
                                .frame(minWidth: HZChronoHyrox.colonneDEcart, alignment: .trailing)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            if let perte = b.plusGrossePerte {
                HZPlaque(fond: HZCouleur.aplat) {
                    Text(verbatim: titreDeLaPerte(perte))
                        .hzTexte(.c15, .gras)
                        .foregroundStyle(HZCouleur.blanc)
                    Text(verbatim: phraseDeLaPerte(perte, bilan: b, promettre: promettre))
                        .hzParagraphe(.c14, .medium, interligne: HZLive.interligne)
                        .foregroundStyle(HZCouleur.secondaireSurSombre)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func titreDeLaPerte(_ perte: BilanHyrox.Perte) -> String {
        switch perte {
        case .transitions: return String(localized: "Là où tu as perdu le plus : les transitions")
        case .course: return String(localized: "Là où tu as perdu le plus : la course")
        case .station(let nom, _): return String(localized: "Là où tu as perdu le plus : \(nom)")
        }
    }

    /// Ce qui se passe ensuite n'est dit que quand le plan le fait vraiment (voir `AjustementHyrox`).
    private func phraseDeLaPerte(_ perte: BilanHyrox.Perte, bilan: BilanHyrox, promettre: Bool) -> String {
        switch perte {
        case .transitions(let s):
            let constat = String(localized: "\(TimeFormat.horloge(Double(s))) de plus que prévu en Roxzone.")
            // Un circuit ne décide pas de la consigne des transitions (`AjustementHyrox.apres`).
            return promettre && bilan.transitionsADerape && !ChronoHyrox.estUnCircuit(run?.sessionKind)
                ? constat + " " + String(localized: "La course compromise de la semaine prochaine te demandera de les chronométrer.")
                : constat
        case .course(let s):
            return String(localized: "\(TimeFormat.horloge(Double(s))) de plus que prévu sur les kilomètres.")
        case .station(let nom, let s):
            let constat = String(localized: "\(TimeFormat.horloge(Double(s))) de plus que sa cible.")
            // Seulement si c'est bien CETTE station que le plan renforcera : la plus grosse perte
            // en secondes n'est pas toujours la plus en retard en proportion.
            let rang = bilan.etapes.first { $0.genre == .station && $0.libelle == nom }?.station
            return promettre && rang != nil && rang == bilan.stationEnRetard?.rawValue
                ? constat + " " + String(localized: "Tes prochains circuits de stations l'incluront.")
                : constat
        }
    }

    private func encouragementsRecus(_ noms: [String]) -> some View {
        HStack(spacing: HZEspace.entreTuiles) {
            HZIcone(dessin: .coeur, cote: HZResume.coteDuTrophee, couleur: HZCouleur.blanc)
                .frame(width: HZResume.disqueDuTrophee, height: HZResume.disqueDuTrophee)
                .background(HZCouleur.aplat, in: Circle())
            VStack(alignment: .leading, spacing: HZEspace.entrePilules) {
                Text("Encouragements reçus en courant")
                    .hzTexte(.c15, .gras)
                    .foregroundStyle(HZCouleur.encre)
                Text(verbatim: noms.formatted(.list(type: .and)))
                    .hzParagraphe(.c14, .medium, interligne: HZLive.interligne)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .padding(.horizontal, HZEspace.groupe)
        .padding(.vertical, HZEspace.tuile)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HZCouleur.surfaceClaire, in: RoundedRectangle(cornerRadius: HZRayon.bandeau, style: .circular))
    }

    @ViewBuilder
    private func carteDesEfforts(_ efforts: EffortsDeLaSortie,
                                 exploits: [DistanceDEffort: MeilleursEfforts.Exploit],
                                 date: Date) -> some View {
        let distances = DistanceDEffort.allCases.filter { efforts[$0] != nil }
        HZTitreDeSection(titre: String(localized: "Meilleurs efforts"))
            .padding(.top, HZEspace.entreSections)
        VStack(spacing: 0) {
            ForEach(distances) { distance in
                if let secondes = efforts[distance] {
                    HZLigneDeTemps(distance: distance.libelle,
                                   temps: PaceModel.formatDuration(secondes),
                                   precision: libelleDExploit(exploits[distance], date: date),
                                   filet: distance != distances.last)
                }
            }
        }
        .padding(.top, HZEspace.sousUnTitre)
    }

    @ViewBuilder
    private func carnetDeLaSeance(_ series: [SerieFaite]) -> some View {
        let groupes = CarnetDeForce.parExercice(series)
        HZTitreDeSection(titre: String(localized: "Ton carnet"))
            .padding(.top, HZEspace.entreSections)
        VStack(spacing: 0) {
            // Par identifiant d'exercice, et pas par un chemin dans le tuple : chaque exercice
            // n'apparaît qu'une fois dans `parExercice`.
            ForEach(groupes.map { $0.exercice.id }, id: \.self) { id in
                if let groupe = groupes.first(where: { $0.exercice.id == id }) {
                    HZLigneDeTemps(distance: groupe.exercice.nom,
                                   temps: Self.volumeEcrit(groupe.series, unite: groupe.exercice.unite),
                                   precision: Self.chargeEcrite(groupe.series),
                                   filet: id != groupes.last?.exercice.id)
                }
            }
        }
        .padding(.top, HZEspace.sousUnTitre)
        HZCarteDesMuscles(series: CarnetDeForce.seriesParMuscle(series))
            .padding(.top, HZEspace.groupe)
    }

    /// « 4 × 8 », ou « 8, 8, 6 » quand les séries différaient.
    private static func volumeEcrit(_ series: [SerieFaite], unite: ExerciceDeForce.Unite) -> String {
        let quantites = series.map(\.quantite)
        if Set(quantites).count == 1, let q = quantites.first {
            return "\(series.count) × " + CarnetDeForceSection.quantiteEcrite(q, unite: unite)
        }
        return quantites.map { CarnetDeForceSection.quantiteEcrite($0, unite: unite) }.joined(separator: ", ")
    }

    /// « jusqu'à 42,5 kg », nil sans charge.
    private static func chargeEcrite(_ series: [SerieFaite]) -> String? {
        guard let max = series.compactMap(\.chargeKg).max() else { return nil }
        return String(localized: "jusqu'à \(CarnetDeForceSection.chargeEcrite(max)) kg")
    }

    private func libelleDExploit(_ exploit: MeilleursEfforts.Exploit?, date: Date) -> String? {
        switch exploit {
        case .some(.record): return String(localized: "Nouveau record")
        case .some(.meilleurDeLAnnee):
            let annee = String(Calendar.current.component(.year, from: date))
            return String(localized: "Meilleur temps de \(annee)")
        case nil: return nil
        }
    }

    private func recordBanner(_ kind: RecordKind) -> some View {
        HStack(spacing: HZEspace.entreTuiles) {
            HZIcone(dessin: .trophee, cote: HZResume.coteDuTrophee, couleur: HZCouleur.blanc)
                .frame(width: HZResume.disqueDuTrophee, height: HZResume.disqueDuTrophee)
                .background(HZCouleur.aplat, in: Circle())
            Text(kind == .overall ? String(localized: "Nouveau record personnel !")
                                  : String(localized: "Meilleur temps sur ce parcours !"))
                .hzParagraphe(.c14, .medium, interligne: HZLive.interligne)
                .foregroundStyle(HZCouleur.encre)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, HZEspace.groupe)
        .padding(.vertical, HZEspace.tuile)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HZCouleur.surfaceClaire, in: RoundedRectangle(cornerRadius: HZRayon.bandeau, style: .circular))
    }

    // MARK: Le palier, et la marche suivante

    /// Le bandeau du trophée, avec « Ton premier 10 km ! » ; puis, quand il y en a, trois courses de
    /// la distance suivante. Sans course à proposer (objectif daté, pas de compte, rien dans la
    /// fenêtre), le bandeau reste seul : il ne promet rien qu'il ne montre.
    private func palierFranchi(_ palier: PalierDeDistance) -> some View {
        VStack(alignment: .leading, spacing: HZEspace.entreTuiles) {
            HStack(spacing: HZEspace.entreTuiles) {
                HZIcone(dessin: .trophee, cote: HZResume.coteDuTrophee, couleur: HZCouleur.blanc)
                    .frame(width: HZResume.disqueDuTrophee, height: HZResume.disqueDuTrophee)
                    .background(HZCouleur.aplat, in: Circle())
                VStack(alignment: .leading, spacing: HZEspace.entrePilules) {
                    Text(palier.felicitation)
                        .hzTexte(.c15, .gras)
                        .foregroundStyle(HZCouleur.encre)
                    if !coursesDeLaSuite.isEmpty || palier.suivant == nil {
                        Text(palier.phraseDeLaSuite)
                            .hzParagraphe(.c14, .medium, interligne: HZLive.interligne)
                            .foregroundStyle(HZCouleur.secondaireSurClair)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            if !coursesDeLaSuite.isEmpty {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: HZExplorer.entreLesTuiles) {
                        ForEach(Array(coursesDeLaSuite.enumerated()), id: \.element.id) { index, course in
                            HZTuileDeCourse(entete: course.jourDeTuile,
                                            distance: PalierDeDistance.formatDeLaSuite(course, apres: palier)
                                                .map { Distances.valeur($0) } ?? course.grandeEtiquette,
                                            nom: course.name,
                                            note: UneCoursePourToi.semainesAvant(course).map {
                                                String(localized: "Dans \($0) semaines")
                                            },
                                            couleur: HZIntensite.allCases[index % HZIntensite.allCases.count].couleur,
                                            discipline: HZDiscipline(discipline: course.discipline)) {
                                Analytics.shared.track(.courseProposeeOuverte, ["from": .string("milestone")])
                                appState.ouvrirLaCourse(course)
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.horizontal, HZEspace.groupe)
        .padding(.vertical, HZEspace.tuile)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HZCouleur.surfaceClaire, in: RoundedRectangle(cornerRadius: HZRayon.bandeau, style: .circular))
    }

    /// LA FÊTE, UNE FOIS PAR SORTIE, à la fin d'une sortie et pas en relisant une ancienne : un
    /// palier d'abord (« Premier 10 km »), sinon un record personnel. Pas de fête si le téléphone
    /// demande moins de mouvement : la vibration la remplace.
    private func feterSiBesoin(_ run: RunRecord) {
        guard !isHistorical, !reduceMotion, PalierDeDistance.doitFeter(run.date) else { return }
        if let palier = palier(de: run) {
            fete = (palier.titreCourt, palier.marcheSuivante)
        } else if recordKind(for: run) == .overall {
            fete = (String(localized: "Record"), String(localized: "Nouveau record personnel !"))
        } else {
            return
        }
        PalierDeDistance.noterLaFete(run.date)
    }

    /// Les courses de la marche suivante : seulement à la fin d'une sortie (pas en relisant une
    /// ancienne), pour un objectif SANS date (qui prépare déjà une course n'a pas besoin qu'on lui
    /// en propose une autre), avec un compte (le calendrier en demande un). La mesure part une fois
    /// par sortie, avec le nombre de courses montrées.
    private func chargerLaSuite(apres run: RunRecord) async {
        guard !isHistorical, let palier = palier(de: run) else { return }
        var courses: [RaceEvent] = []
        if palier.suivant != nil, UneCoursePourToi.concerne(appState.profile.goalId) {
            let candidates: [RaceEvent]
            if Demonstration.enCours {
                candidates = appState.cachedUpcomingRaces ?? []
            } else if appState.auth.isSignedIn, let suite = palier.suivant {
                candidates = (try? await ClubService(auth: appState.auth)
                    .upcomingRaces(discipline: "run", distance: suite.filtre)) ?? []
            } else {
                candidates = []
            }
            courses = PalierDeDistance.coursesSuivantes(apres: palier, parmi: candidates,
                                                        pays: Locale.current.region?.identifier)
        }
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? nil : .default) { coursesDeLaSuite = courses }
        if PalierDeDistance.doitMesurer(run.date) {
            PalierDeDistance.noterLaMesure(run.date)
            Analytics.shared.track(.palierFranchi, ["distance": .string(palier.mesure),
                                                   "races": .string(String(courses.count))])
        }
    }

    // MARK: Les actions

    /// Le ressenti d'abord : c'est l'action de l'ÉCRAN, celle qui nourrit le plan. Puis, comme au canvas,
    /// Partager et Détail.
    private func actions(_ run: RunRecord) -> some View {
        VStack(spacing: HZEspace.entreCommandes) {
            if !isHistorical {
                HZBoutonPilule(libelle: String(localized: "Donner mon ressenti"), hauteur: .grande,
                               fond: HZCouleur.accent, couleur: HZCouleur.encreSurAccent, etendu: true) {
                    Haptics.selection()
                    showDebrief = true
                }
                .accessibilityIdentifier("recap-ressenti")
            }
            HStack(spacing: HZEspace.entreCommandes) {
                partager
                if !isHistorical {
                    // « Historique », et non « Détail » : le détail de CETTE sortie (ses kilomètres, son
                    // dénivelé) est plus bas sur cet écran même, et le bouton ouvre la liste des sorties.
                    HZBoutonPilule(libelle: String(localized: "Historique"), hauteur: .grande,
                                   fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre) {
                        appState.go(.history)
                    }
                }
            }
            strava(run)
        }
        .task { if appState.etatStrava == nil { await appState.rafraichirStrava() } }
    }

    /// STRAVA : le lien vers l'activité quand la sortie y est (avec le texte que Strava impose,
    /// « View on Strava »), sinon le bouton pour l'y envoyer quand Strava est connecté et le permet.
    /// Rien pour une sortie qui VIENT de Strava, ni quand Strava n'est pas connecté.
    @ViewBuilder private func strava(_ run: RunRecord) -> some View {
        if let activite = run.stravaEnvoyeeId, let lien = StravaPartage.lien(activite) {
            Link(destination: lien) {
                Text(verbatim: "View on Strava")
                    .hzTexte(.c15, .gras)
                    .foregroundStyle(HZCouleur.encre)
                    .underline()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, HZEspace.entreCommandes)
            }
        } else if run.stravaActivityId == nil, appState.etatStrava?.peutEnvoyer == true {
            HZBoutonPilule(libelle: envoiStravaEnCours ? String(localized: "Envoi sur Strava…")
                                                        : String(localized: "Envoyer sur Strava"),
                           hauteur: .grande, fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre, etendu: true) {
                envoiStravaEnCours = true
                Task {
                    if await appState.envoyerSurStrava(run) { Haptics.success() }
                    envoiStravaEnCours = false
                }
            }
            .disabled(envoiStravaEnCours)
        }
    }

    /// Le partage de la carte : actif quand l'image est rendue, éteint avant (la section est TOUJOURS
    /// là, pour qu'elle ne surgisse pas en cours de défilement sous le doigt).
    @ViewBuilder private var partager: some View {
        if let shareImage {
            // LE LIEN VOYAGE AVEC L'IMAGE (chantier 10 du check-up) : une affiche sans lien
            // demandait de retenir un nom et d'aller le chercher. Publiée au club, la sortie a sa
            // page ; sinon, la fiche App Store. Voir `Liens.sortiePartagee`.
            ShareLink(item: shareImage,
                      message: Text(verbatim: Liens.sortiePartagee(clientId: run?.clubClientId).absoluteString),
                      preview: SharePreview("Ma course sur Haizo", image: shareImage)) {
                libelleDePartage
            }
            .buttonStyle(.plain)
        } else {
            libelleDePartage.opacity(HZResume.opaciteEteinte)
        }
    }

    private var libelleDePartage: some View {
        HStack(spacing: HZEspace.entrePilules) {
            HZIcone(dessin: .partager, cote: HZResume.cotePartage, couleur: HZCouleur.blanc)
            Text("Partager").hzTexte(.c16, .gras).foregroundStyle(HZCouleur.blanc)
        }
        .frame(maxWidth: .infinity)
        .frame(height: HZHauteurDeBouton.grande.rawValue)
        .background(HZCouleur.aplat, in: Capsule())
        .contentShape(Capsule())
    }

    // MARK: L'élévation

    private func elevationCard(_ run: RunRecord) -> some View {
        let altitudes = run.route.compactMap(\.altitude)
        let minAlt = altitudes.min() ?? 0
        let maxAlt = altitudes.max() ?? 0
        return VStack(alignment: .leading, spacing: HZEspace.entreCommandes) {
            ElevationProfileView(route: run.route, lineColor: HZCouleur.accent)
                .frame(height: HZResume.hauteurDeLElevation)
                // La forme de la montée n'a rien à dire à VoiceOver : les chiffres dessous, eux, sont
                // combinés dans le libellé de cette carte.
                .accessibilityHidden(true)
            HStack {
                Text(verbatim: "\(Int(minAlt.rounded())) m")
                Spacer()
                Text("+\(run.elevationGainM) m D+").foregroundStyle(HZCouleur.encre)
                Spacer()
                Text(verbatim: "\(Int(maxAlt.rounded())) m")
            }
            .hzTexte(.c13, .semi, tabulaire: true)
            .foregroundStyle(HZCouleur.secondaireSurClair)
        }
        .padding(HZEspace.groupe)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HZCouleur.surfaceClaire, in: RoundedRectangle(cornerRadius: HZRayon.groupe, style: .circular))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(String(localized: "Profil d'élévation, de \(Int(minAlt.rounded())) à \(Int(maxAlt.rounded())) mètres, dénivelé positif \(run.elevationGainM) mètres"))
    }

    // MARK: La carte à partager

    /// L'aperçu est la carte telle qu'on la partagera : au format story, sur un fond qui la fait lire
    /// (elle est transparente : sombre pour le texte blanc, gris clair pour le noir). Les styles la
    /// rendent à nouveau.
    private func partage(_ run: RunRecord) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HZTitreDeSection(titre: String(localized: "Partage ta course"))
            Group {
                if let shareImage {
                    shareImage
                        .resizable()
                        .scaledToFit()
                } else if shareRenderFailed {
                    // `ImageRenderer.uiImage` peut revenir nil sous pression mémoire : sans ceci le
                    // rond tournait sans fin et le partage restait éteint pour de bon.
                    VStack(spacing: HZEspace.entreCommandes) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(HZPolice.texte(.c20, .semi))
                            .accessibilityHidden(true)
                        HZBoutonPilule(libelle: String(localized: "Réessayer"), hauteur: .petite,
                                       fond: shareTextColor.encreSurApercu,
                                       couleur: shareTextColor.fondDeLApercu) { renderShareCard(for: run) }
                    }
                    .foregroundStyle(shareTextColor.encreSurApercu)
                } else {
                    ProgressView().tint(shareTextColor.encreSurApercu)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: HZResume.hauteurDeLApercu)
            .background(shareTextColor.fondDeLApercu, in: RoundedRectangle(cornerRadius: HZRayon.carteDuFil, style: .circular))
            .padding(.top, HZEspace.sousUnTitre)

            HStack(spacing: HZEspace.entrePilules) {
                ForEach(ShareCardTextColor.allCases.filter { !$0.estUnPlan || StoryDeSortie.traceAPartager(run.route) != nil }) { style in
                    HZFiltre(libelle: style.label, actif: shareTextColor == style, fond: .clair) {
                        shareTextColor = style
                        renderShareCard(for: run)
                    }
                }
            }
            .padding(.top, HZEspace.entreCommandes)

            autresSorties(run)
                .padding(.top, HZEspace.groupe)
        }
    }

    /// Ce qu'on peut faire de plus de la sortie, en une seule liste : la vidéo, l'export, la publication,
    /// et en dernier « Signaler un problème », toujours là.
    /// L'itinéraire n'est proposé que s'il y a vraiment quelque chose à publier : un compte pour en être
    /// l'autrice, et un tracé qui survit au rognage des extrémités. Une ligne qui annoncerait « trop court »
    /// serait une fausse promesse.
    ///
    /// Le signalement part d'ici parce que c'est ici qu'on voit qu'une sortie est fausse (distance,
    /// tracé, chrono) : avec ses chiffres et sa source joints, sans son tracé. Voir `Signalement`.
    @ViewBuilder
    private func autresSorties(_ run: RunRecord) -> some View {
        let video = peutFaireUneVideo(run)
        let gpx = GPXExporter.fileURL(for: run)
        let itineraire = appState.auth.isSignedIn && RouteGeometry.shareablePayload(run.route) != nil
        // La collection. Pas avant le ressenti d'une sortie qui vient de finir : quitter d'ici
        // sauterait l'avertissement de `closeRecap`, et la série et les XP attendent ce ressenti.
        let collection = isHistorical || run.debriefedAt != nil
        VStack(spacing: 0) {
            PhotosPicker(selection: $photoChoisie, matching: .images) {
                ligneDePhoto(run.photo == nil ? String(localized: "Ajouter une photo") : String(localized: "Changer la photo"))
            }
            .buttonStyle(.plain)
            .onChange(of: photoChoisie) { _, item in
                Task { await garderLaPhoto(item, pour: run) }
            }
            filetHorizontal
            if run.photo != nil {
                Button {
                    Haptics.selection()
                    run.photo = nil
                    photoChoisie = nil
                } label: {
                    ligneDePhoto(String(localized: "Retirer la photo"))
                }
                .buttonStyle(.plain)
                filetHorizontal
            }
            if collection {
                Button {
                    Haptics.selection()
                    if isHistorical { dismiss() }
                    appState.go(.collection)
                } label: {
                    ligneDAction(dessin: .trophee, titre: String(localized: "Voir ma collection"))
                }
                .buttonStyle(.plain)
                filetHorizontal
            }
            if video {
                ligneVideo(for: run)
            }
            if let gpx {
                if video { filetHorizontal }
                ShareLink(item: gpx) {
                    ligneDAction(dessin: .partager, titre: String(localized: "Exporter en GPX"))
                }
                .buttonStyle(.plain)
            }
            if itineraire {
                if video || gpx != nil { filetHorizontal }
                Button {
                    Haptics.selection()
                    showPublishRoute = true
                } label: {
                    ligneDAction(dessin: .itineraire, titre: String(localized: "Publier l'itinéraire"))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Publier l'itinéraire"))
            }
            if video || gpx != nil || itineraire { filetHorizontal }
            Button {
                Haptics.selection()
                signaler(run)
            } label: {
                ligneDAction(dessin: .drapeau, titre: String(localized: "Signaler un problème"))
            }
            .buttonStyle(.plain)
            .accessibilityHint(String(localized: "Ouvre un courriel prérempli avec la version de l'app et les chiffres de la sortie, sans son tracé."))
        }
        .background(HZCouleur.surfaceClaire, in: RoundedRectangle(cornerRadius: HZRayon.groupe, style: .circular))
    }

    private func signaler(_ run: RunRecord) {
        let ecran: Signalement.Ecran = isHistorical ? .sortie : .finDeCourse
        let corps = Signalement.corps(ecran: ecran,
                                      contexte: Signalement.contexte(de: run, incident: appState.incident(de: run)))
        Signalement.envoyer(ecran: ecran, corps: corps, avec: openURL, appState: appState)
    }

    private func ligneDePhoto(_ titre: String) -> some View {
        HStack(spacing: HZEspace.entreCommandes) {
            Image(systemName: "photo")
                .font(HZPolice.texte(.c17, .semi))
                .frame(width: HZResume.cotePartage, height: HZResume.cotePartage)
                .accessibilityHidden(true)
            Text(titre)
                .hzTexte(.c16, .semi)
                .frame(maxWidth: .infinity, alignment: .leading)
            HZChevron()
        }
        .foregroundStyle(HZCouleur.encre)
        .padding(.horizontal, HZEspace.groupe)
        .frame(minHeight: HZResume.hauteurDeLaLigne)
        .contentShape(Rectangle())
    }

    /// La photo choisie, réduite et compressée, gardée sur la sortie. Elle reste sur le téléphone.
    private func garderLaPhoto(_ item: PhotosPickerItem?, pour run: RunRecord) async {
        guard let item, let donnees = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: donnees),
              let jpeg = image.resized(maxDimension: HZCiel.coteMaxDeLaPhoto, echelle: HZCiel.echelleDeLaPhoto)
                .jpegData(compressionQuality: HZCiel.qualiteDeLaPhoto)
        else {
            if item != nil { appState.toast(String(localized: "Cette photo n'a pas pu être ouverte. Essaies-en une autre.")) }
            return
        }
        await MainActor.run {
            run.photo = jpeg
            Haptics.success()
        }
    }

    private func ligneDAction(dessin: HZDessin, titre: String) -> some View {
        HStack(spacing: HZEspace.entreCommandes) {
            HZIcone(dessin: dessin, cote: HZResume.cotePartage, couleur: HZCouleur.encre)
            Text(titre)
                .hzTexte(.c16, .semi)
                .frame(maxWidth: .infinity, alignment: .leading)
            HZChevron()
        }
        .foregroundStyle(HZCouleur.encre)
        .padding(.horizontal, HZEspace.groupe)
        .frame(minHeight: HZResume.hauteurDeLaLigne)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// Trois états, une seule ligne : à faire, en train de se faire, à partager.
    @ViewBuilder
    private func ligneVideo(for run: RunRecord) -> some View {
        if let videoURL {
            ShareLink(item: videoURL) {
                ligneDAction(dessin: .partager, titre: String(localized: "Partager la vidéo"))
            }
            .buttonStyle(.plain)
        } else if videoEnCours != nil {
            VStack(alignment: .leading, spacing: HZEspace.entrePilules) {
                HStack(spacing: HZEspace.entreCommandes) {
                    HZIcone(dessin: .lecture, cote: HZResume.cotePartage, couleur: HZCouleur.encre)
                    Text(String(localized: "Je fabrique ta vidéo…")).hzTexte(.c16, .semi)
                }
                // L'avancement est réel, image par image : c'est la seule chose qui dise que l'app
                // travaille plutôt qu'elle ne bloque.
                Capsule()
                    .fill(HZCouleur.filetGroupe)
                    .frame(height: HZResume.hauteurDeLaJauge)
                    .overlay(alignment: .leading) {
                        GeometryReader { geo in
                            Capsule().fill(HZCouleur.accent)
                                .frame(width: geo.size.width * min(max(videoAvancement, 0), HZLive.progressionPleine))
                        }
                    }
            }
            .foregroundStyle(HZCouleur.encre)
            .padding(.horizontal, HZEspace.groupe)
            .padding(.vertical, HZMesuresDeLigne.margeDeSortie)
            .frame(minHeight: HZResume.hauteurDeLaLigne)
        } else {
            Button {
                Haptics.selection()
                lanceLaVideo(for: run)
            } label: {
                ligneDAction(dessin: .lecture, titre: String(localized: "Faire ma vidéo"))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Le rendu de la carte

    private func renderShareCard(for run: RunRecord) {
        // L'AFFICHE se compose et se rend tout de suite : elle n'attend rien du réseau.
        if shareTextColor == .affiche {
            let numero = (allRuns.firstIndex { $0.persistentModelID == run.persistentModelID } ?? allRuns.count) + 1
            let renderer = ImageRenderer(content: AfficheDeSortieVue(affiche: .de(run, numero: numero))
                .environment(\.colorScheme, .light))
            renderer.scale = HZResume.echelleDeRendu
            guard let uiImage = renderer.uiImage else {
                shareRenderFailed = true
                return
            }
            shareRenderFailed = false
            shareImage = Image(uiImage: uiImage)
            return
        }
        // LA STORY AVEC LE PLAN se rend en deux temps : le plan (asynchrone, sur le téléphone), puis
        // la story par-dessus. Sans tracé partageable, l'autocollant transparent prend sa place.
        if shareTextColor.estUnPlan {
            guard let trace = StoryDeSortie.traceAPartager(run.route) else {
                shareTextColor = .blanc
                renderShareCard(for: run)
                return
            }
            let sombre = shareTextColor == .planDeNuit
            let titre = palier(de: run)?.titreCourt
                ?? (recordKind(for: run) == .overall ? String(localized: "Record") : run.titreAffiche)
            shareImage = nil
            shareRenderFailed = false
            Task { @MainActor in
                guard let plan = await StoryDeSortie.plan(de: trace, taille: HZStory.tailleDuPlan, sombre: sombre) else {
                    shareRenderFailed = true
                    return
                }
                // Le style a pu changer pendant le rendu du plan : on ne pose pas une story périmée.
                guard shareTextColor.estUnPlan, (shareTextColor == .planDeNuit) == sombre else { return }
                // Une image partagée garde ses couleurs, quel que soit le mode de l'écran.
                let renderer = ImageRenderer(content: StoryDeSortieView(run: run, plan: plan, sombre: sombre, titre: titre)
                    .environment(\.colorScheme, .light))
                renderer.scale = HZResume.echelleDeRendu
                guard let uiImage = renderer.uiImage else {
                    shareRenderFailed = true
                    return
                }
                shareImage = Image(uiImage: uiImage)
            }
            return
        }
        let renderer = ImageRenderer(content: RunShareCardView(
            run: run,
            textColor: shareTextColor,
            isPersonalRecord: recordKind(for: run) != nil
        ).environment(\.colorScheme, .light))
        renderer.scale = HZResume.echelleDeRendu // retina-quality output at the card's 360×640pt logical size
        // `isOpaque` defaults to false, which is exactly what the card needs — anything left
        // unpainted in the view keeps its alpha in the rendered UIImage, so the PNG layers
        // cleanly over any photo.
        guard let uiImage = renderer.uiImage else {
            shareRenderFailed = true
            return
        }
        shareRenderFailed = false
        shareImage = Image(uiImage: uiImage)
    }

    /// Y a-t-il de quoi faire une vidéo ?
    ///
    /// Le MÊME test que la publication d'itinéraire juste au-dessus, et pour la même raison : un
    /// bouton qui ouvrirait un échec « ce parcours est trop court » serait une fausse promesse.
    /// On ne construit pas le déroulé pour le savoir — il rejouerait le dénivelé sur six cents
    /// points à chaque évaluation du corps de la vue.
    /// En paramètre et non lu sur `self` : `run` est OPTIONNEL ici — c'est la dernière course ou
    /// celle de l'historique — et le corps de la vue l'a déjà déballé là où ce test sert.
    private func peutFaireUneVideo(_ run: RunRecord) -> Bool {
        run.durationSeconds > 0 && run.distanceKm > 0
            && RouteGeometry.shareablePayload(run.route) != nil
    }

    private func lanceLaVideo(for run: RunRecord) {
        videoAvancement = 0
        // `@MainActor in`, comme le rendu de la carte juste au-dessus : `RunVideoRenderer` y est
        // isolé, et c'est là que vivent les `@State` qu'on écrit en chemin. Sans l'annotation,
        // la tâche n'hérite pas de l'acteur et chaque ligne après un `await` serait ailleurs.
        videoEnCours = Task { @MainActor in
            do {
                let url = try await RunVideoRenderer.fabrique(run) { part in
                    videoAvancement = part
                }
                videoURL = url
                Haptics.success()
                Analytics.shared.track(.runVideoMade, [
                    "discipline": .string(run.discipline.rawValue)
                ])
            } catch RunVideoRenderer.Echec.annulee {
                // Elle a quitté l'écran : rien à dire, et surtout pas une alerte sur un écran
                // qu'elle ne regarde plus.
            } catch {
                appState.toast(String(localized: "La vidéo n'a pas pu être fabriquée. Réessaie."))
            }
            videoEnCours = nil
        }
    }
}
