import SwiftUI
import CoreLocation

/// EXPLORER, d'après le canvas « Explorer » : où courir et quoi courir, sans rien avoir à taper.
///
/// Un champ qui ouvre la carte de recherche, cinq filtres, l'itinéraire le plus gardé autour de soi en
/// vedette, et les courses qui approchent. Rien de nouveau côté données : ce sont les itinéraires que
/// d'autres ont publiés (`fetchRoutesNearby`), les courses les plus suivies (`upcomingRaces`) et les clubs
/// qu'on peut rejoindre (`suggestedClubs`), les mêmes appels que les écrans du hub du Club, qui restent
/// la porte vers la carte, les pages de course et les clubs.
///
/// Honnête quand il n'y a rien : sans localisation, pas d'itinéraire en vedette (et un lien vers les
/// Réglages si elle a été refusée) ; sans réseau, le motif réel de la panne.
///
/// LE FILTRE CLUBS est la découverte des clubs : une carte en aplat de couleur par club (son nom, sa
/// ville, ses membres, et dans une pilule comment on y entre — Ouvert, Sur demande, Sur code), un
/// champ pour en chercher un par son nom, et l'entrée « avec un code » pour un club sur code, qui ne
/// se trouve nulle part ailleurs. Toucher une carte ouvre la fiche du club (`ClubFicheView`).
/// Les filtres d'Explorer. Hors de la vue parce que l'accueil les nomme aussi : ses catégories
/// ouvrent Explorer sur le filtre correspondant (`AppState.ouvrirExplorer`).
///
/// « ROUTE » LISTE DES COURSES SUR ROUTE, comme « Trail » et « HYROX » listent les leurs. Il listait
/// des itinéraires : trois filtres voisins, deux sortes de contenu, et rien pour le dire. Les
/// itinéraires ont leur propre filtre, qui porte leur nom. Décision de Charlotte, 23 novembre.
enum FiltreDExplorer: CaseIterable, Identifiable {
    // « Clubs » AVANT « Itinéraires ». La rangée défile, et sur un écran de 390 points seules les
    // cinq premières pilules se voient (la cinquième coupée, ce qui dit qu'il y en a d'autres).
    // Avec « Itinéraires » en cinquième, « Clubs » sortait entièrement de l'écran : l'entrée pour
    // rejoindre un club devenait invisible, et le test de capture ne pouvait plus la toucher. Les
    // itinéraires, eux, sont déjà sous « Pour toi ».
    // « Dossards » en dernier, pour la même raison : ne pas pousser « Clubs » hors de l'écran.
    //
    // « TRIATHLON » ENTRE LE TRAIL ET LE HYROX (chantier A du plan pratique) : il n'avait aucun
    // filtre, ni ici ni sur l'accueil. « Clubs » passe sixième, donc hors de l'écran à l'arrivée :
    // la rangée défile jusqu'au filtre choisi (`filtres`), et l'entrée habituelle des clubs est
    // désormais « Rejoindre un club », dans la Communauté.
    case pourToi, route, trail, triathlon, hyrox, clubs, itineraires, dossards
    var id: Self { self }
    var libelle: String {
        switch self {
        case .pourToi: return String(localized: "Pour toi")
        case .route: return String(localized: "Route")
        case .trail: return String(localized: "Trail")
        case .triathlon: return String(localized: "Triathlon")
        case .hyrox: return String(localized: "HYROX")
        case .itineraires: return String(localized: "Itinéraires")
        case .clubs: return String(localized: "Clubs")
        case .dossards: return String(localized: "Dossards")
        }
    }
}

struct ExplorerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var filtre: Filtre = .pourToi
    @State private var itineraires: [SharedRoute] = []
    @State private var courses: [RaceEvent] = []
    /// Les courses qu'elle prépare : la plus proche ouvre « Pour toi ».
    @State private var mesCourses: [RaceEvent] = []
    /// Les courses de trail et de HYROX, demandées au serveur À PART : « Courses à venir » ne garde que les
    /// plus proches, et un trail de juin n'y figure pas tant que dix marathons le précèdent.
    @State private var coursesDeRoute: [RaceEvent] = []
    @State private var coursesDeTrail: [RaceEvent] = []
    @State private var coursesHyrox: [RaceEvent] = []
    @State private var coursesDeTriathlon: [RaceEvent] = []
    @State private var clubs: [ClubSearchResult] = []
    /// LA BOURSE AUX DOSSARDS (chantier 10 du check-up), chargée à la première ouverture du filtre.
    /// `nil` : pas encore demandée. Sa panne est à part : elle ne doit pas vider les autres filtres.
    @State private var dossards: [AnnonceDeDossard]?
    @State private var panneDesDossards: String?
    /// Pourquoi les clubs proposés n'ont pas pu être chargés, ou nil. Distinct d'une liste vide :
    /// « aucun club à te proposer » et « impossible de charger » ne se disent pas pareil.
    @State private var panneDesClubs: String?
    @State private var rechercheDeClub = ""
    @State private var clubsTrouves: [ClubSearchResult] = []
    @State private var rechercheEnCours = false
    @State private var panneDeRecherche: String?
    @State private var tacheDeRecherche: Task<Void, Never>?
    @State private var ficheOuverte: ClubFicheOuverte?
    @State private var codeOuvert = false
    @State private var enChargement = true
    @State private var panne: String?
    @State private var itineraireOuvert: SharedRoute?
    @State private var courseOuverte: RaceEvent?
    /// « Créer une boucle », depuis « Pour toi » (voir `BoucleSheet`).
    @State private var boucleOuverte = false
    /// D'où la course a été ouverte, pour que sa page s'en déploie. Voir `HZSourceDeZoom`.
    @State private var sourceDuZoom = ""
    @Namespace private var zoom
    @State private var position = LocationPermission()

    private typealias Filtre = FiltreDExplorer

    private var service: ClubService { ClubService(auth: appState.auth) }

    // MARK: - La page

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // L'ONGLET DES COURSES S'OUVRE SUR LA QUESTION DES COURSES. Le champ demandait « Où
                // cours-tu aujourd'hui ? » et menait aux itinéraires, qui ont leur filtre juste
                // dessous. Il mène au calendrier entier : toutes les disciplines, la recherche par
                // nom, ses propres courses, et la création d'une course qui n'y est pas.
                HZChampDExploration(question: String(localized: "Quelle course vises-tu ?"),
                                    precision: String(localized: "Route, trail, triathlon, HYROX · tout le calendrier")) {
                    appState.openRacesTabOnNextVisit = true
                    appState.go(.club)
                }
                filtres
                    .padding(.top, HZExplorer.sousLeChamp)
                contenu
                    .padding(.top, HZExplorer.sousLesFiltres)
            }
            .padding(.horizontal, HZEspace.marge)
            .padding(.top, HZEspace.haut)
            .padding(.bottom, HZExplorer.basDePage)
        }
        .scrollIndicators(.hidden)
        .background(HZCouleur.feuille)
        .ignoresSafeArea(edges: .top)
        .statusBarHidden()
        // LE FILTRE DEMANDÉ PAR L'ACCUEIL, lu une fois à l'arrivée puis effacé : une intention de
        // navigation à usage unique, comme `openRacesTabOnNextVisit`. À l'apparition et non dans une
        // tâche : l'écran ne doit pas s'afficher sur « Pour toi » avant de changer de filtre.
        .onAppear {
            if let demande = appState.filtreDExplorerAuProchainPassage {
                filtre = demande
                appState.filtreDExplorerAuProchainPassage = nil
            }
            ouvrirLeClubDuLien()
        }
        // Le lien peut arriver alors qu'Explorer est déjà à l'écran.
        .onChange(of: appState.clubIdDepuisUnLien) { _, _ in ouvrirLeClubDuLien() }
        .onChange(of: appState.auth.isSignedIn) { _, connectee in
            if connectee { ouvrirLeClubDuLien() }
        }
        .task { await charger() }
        .task {
            // Pas en démonstration : la question du système recouvrirait l'écran photographié, et il n'y
            // a pas de position à trouver dans un simulateur de captures.
            guard !Demonstration.enCours else { return }
            position.requestIfNeeded()
            position.requestPosition()
        }
        // Dès qu'on sait où elle est, ou qu'elle vient d'accorder l'autorisation.
        .onChange(of: position.status) { _, _ in position.requestPosition() }
        .onChange(of: position.coordinate?.latitude) { _, _ in Task { await chargerLesItineraires() } }
        .refreshable { await charger() }
        .sheet(item: $itineraireOuvert) { route in
            RouteDetailSheet(route: route) { mise in
                if let index = itineraires.firstIndex(where: { $0.id == mise.id }) { itineraires[index] = mise }
            }
            .hzFeuille(detents: [.medium, .large])
        }
        // PLEIN ÉCRAN, comme depuis la liste des courses : la page d'une course est une destination,
        // pas une parenthèse.
        .fullScreenCover(item: $courseOuverte) { course in
            RacePageView(race: course) { Task { await charger() } }
                .toastDeModale()
                .hzDestinationDeZoom(sourceDuZoom, dans: zoom)
        }
        // La fiche d'un club, et l'entrée par un code : deux feuilles, portées par le corps (qui est à
        // l'écran quel que soit le filtre) et non par la liste, qui n'existe que sous « Clubs ».
        .sheet(item: $ficheOuverte) { fiche in
            ClubFicheView(depart: fiche, onRejoint: apresAdhesion)
                .hzFeuille(detents: [.large])
        }
        .sheet(isPresented: $boucleOuverte) {
            BoucleSheet().hzFeuille(detents: [.large], gereSonBas: true)
        }
        .sheet(isPresented: $codeOuvert) {
            ClubCodeSheet(onRejoint: apresAdhesion)
                .hzFeuille(detents: [.large])
        }
        .onChange(of: rechercheDeClub) { _, nouveau in chercherUnClub(nouveau) }
    }

    private var filtres: some View {
        // Les filtres défilent au-delà de la marge, comme sur le canvas : le dernier peut sortir de
        // l'écran sans être coupé net.
        ScrollViewReader { lecteur in
            ScrollView(.horizontal) {
                HStack(spacing: HZEspace.entrePilules) {
                    ForEach(Filtre.allCases) { option in
                        HZFiltre(libelle: option.libelle, actif: filtre == option, fond: .clair) {
                            Haptics.selection()
                            filtre = option
                        }
                        .id(option)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -HZEspace.marge)
            .contentMargins(.horizontal, HZEspace.marge, for: .scrollContent)
            // Arrivé par « Rejoindre un club » ou une catégorie de l'accueil, le filtre choisi peut
            // être hors de l'écran : la rangée défile jusqu'à lui, sinon rien ne dit où l'on est.
            .onChange(of: filtre) { _, choisi in
                withAnimation(HZMouvement.respecter(reduceMotion, HZMouvement.ecran)) {
                    lecteur.scrollTo(choisi, anchor: .center)
                }
            }
        }
    }

    // MARK: - Ce que chaque filtre montre

    @ViewBuilder private var contenu: some View {
        if enChargement {
            ProgressView()
                .tint(HZCouleur.encre)
                .frame(maxWidth: .infinity)
                .padding(.vertical, HZExplorer.attente)
        } else {
            switch filtre {
            case .pourToi:
                pourToi
            case .route:
                listeDeCourses(coursesDeRoute,
                               vide: String(localized: "Aucune course sur route à venir pour l'instant."))
            case .itineraires:
                listeDItineraires
            case .trail:
                listeDeCourses(coursesDeTrail,
                               vide: String(localized: "Aucune course de trail à venir pour l'instant."))
            case .triathlon:
                listeDeCourses(coursesDeTriathlon,
                               vide: String(localized: "Aucun triathlon à venir pour l'instant."))
            case .hyrox:
                listeDeCourses(coursesHyrox,
                               vide: String(localized: "Aucune course HYROX à venir pour l'instant."))
            case .clubs:
                listeDeClubs
            case .dossards:
                bourseAuxDossards
            }
        }
    }

    /// « POUR TOI » (29 décembre 2026) : une page qui part d'elle. Avant, sans itinéraire autour d'elle,
    /// la page tenait en une phrase et trois tuiles. Dans l'ordre : la course qu'elle prépare (compte à
    /// rebours, cohorte), les départs autour d'elle (les itinéraires les plus gardés, ou une boucle à
    /// créer depuis sa position), les courses de son objectif (HYROX, trail, triathlon, ou sa distance),
    /// les autres courses à venir (son pays d'abord), des clubs à rejoindre, la bourse aux dossards.
    /// Chaque bloc disparaît quand il n'a rien à montrer ; un départ, lui, est toujours là.
    @ViewBuilder private var pourToi: some View {
        let taCourse = SelectionPourToi.taCourse(mesCourses)
        if let taCourse {
            blocDeTaCourse(taCourse)
                .padding(.bottom, HZEspace.entreSections)
        }
        autourDeToi(avecTitre: taCourse != nil || itineraires.count > 1)
        if position.isRefused || position.releveEchoue {
            invitationALaPosition
                .padding(.top, HZEspace.groupe)
        }
        let autres = courses.filter { $0.id != taCourse?.id }
        let objectif = SelectionPourToi.pourTonObjectif(autres, objectif: appState.profile.goalId,
                                                        objectifKm: appState.profile.effectiveRaceDistanceKm)
        if let objectif {
            rangeeDeCourses(titre: objectif.titre, objectif.courses, cle: "objectif")
                .padding(.top, HZEspace.entreSections - HZExplorer.sousLaCarte)
        }
        let aVenir = SelectionPourToi.aVenir(autres, sauf: objectif?.courses ?? [],
                                             pays: Locale.current.region?.identifier)
        if !aVenir.isEmpty {
            rangeeDeCourses(titre: String(localized: "Courses à venir"), aVenir, cle: "rangee")
                .padding(.top, HZEspace.entreSections - HZExplorer.sousLaCarte)
        } else if courses.isEmpty, let panne {
            message(String(localized: "Impossible de charger les courses : \(panne)."))
                .padding(.top, HZEspace.entreSections)
        }
        if !clubs.isEmpty {
            VStack(alignment: .leading, spacing: HZExplorer.sousLesCourses) {
                HZTitreDeSection(titre: String(localized: "Clubs à rejoindre"), lien: String(localized: "Tout voir")) {
                    filtre = .clubs
                }
                cartesDeClubs(Array(clubs.prefix(SelectionPourToi.clubsMontres)))
            }
            .padding(.top, HZEspace.entreSections)
        }
        ligneDesDossards
            .padding(.top, HZEspace.entreSections)
    }

    // MARK: Ta course

    /// LA COURSE QU'ELLE PRÉPARE, en premier : c'est elle qui donne son sens au reste de l'onglet.
    /// La carte ouvre sa page, avec sa cohorte.
    private func blocDeTaCourse(_ course: RaceEvent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HZCarteDeTaCourse(pastille: String(localized: "Ta course"),
                              decompte: SelectionPourToi.decompte(course),
                              discipline: HZDiscipline(discipline: course.discipline),
                              nom: course.name) {
                sourceDuZoom = "tacourse|\(course.id)"
                courseOuverte = course
            }
            .hzSourceDeZoom("tacourse|\(course.id)", dans: zoom)
            Text(course.name)
                .hzTexte(.c17, .gras)
                .foregroundStyle(HZCouleur.encre)
                .padding(.top, HZExplorer.sousLaCarte)
            Text([course.dateLisible, course.city].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                .hzTexte(.c14, .medium)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .padding(.top, HZExplorer.sousLeNomDeLaCarte)
            if let avecToi = coureursAvecToi(course) {
                Text(avecToi)
                    .hzTexte(.c14, .semi)
                    .foregroundStyle(HZCouleur.encre)
                    .padding(.top, HZExplorer.sousLeNomDeLaCarte)
            }
        }
    }

    /// « 142 autres coureurs la préparent avec toi » : le compte du serveur l'inclut, elle.
    private func coureursAvecToi(_ course: RaceEvent) -> String? {
        guard let total = course.followerCount, total > 1 else { return nil }
        let autres = total - 1
        return Pluriel.choisir(autres,
                               String(localized: "\(autres) autre coureur la prépare avec toi"),
                               String(localized: "\(autres) autres coureurs la préparent avec toi"))
    }

    // MARK: Autour de toi

    /// LES DÉPARTS AUTOUR D'ELLE : plusieurs itinéraires en rangée quand il y en a plusieurs, le seul en
    /// grand sinon, et la boucle à créer, en grand quand personne n'a rien publié près d'elle.
    @ViewBuilder private func autourDeToi(avecTitre: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if avecTitre {
                HZTitreDeSection(titre: String(localized: "Autour de toi"),
                                 lien: itineraires.isEmpty ? nil : String(localized: "Tout voir")) {
                    filtre = .itineraires
                }
                .padding(.bottom, HZExplorer.sousLesCourses)
            }
            if itineraires.count > 1 {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: HZExplorer.entreLesTuiles) {
                        ForEach(itineraires.prefix(SelectionPourToi.coursesParRangee)) { route in
                            carteEnVedette(route, hauteur: HZExplorer.hauteurDeLaCarteEnRangee)
                                .frame(width: HZExplorer.largeurDeLaCarteEnRangee)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -HZEspace.marge)
                .contentMargins(.horizontal, HZEspace.marge, for: .scrollContent)
            } else if let vedette = itineraires.first {
                carteEnVedette(vedette)
            }
            if itineraires.isEmpty {
                carteDeLaBoucle
            } else {
                ligneDeLaBoucle
                    .padding(.top, HZEspace.groupe)
            }
        }
    }

    /// SANS ITINÉRAIRE PUBLIÉ AUTOUR D'ELLE, UNE BOUCLE À CRÉER : la même grande carte, avec la forme
    /// que prendra la boucle. La feuille demande la position elle-même et dit quoi faire sans elle.
    private var carteDeLaBoucle: some View {
        VStack(alignment: .leading, spacing: 0) {
            HZCarteDItineraire(distance: Distances.km(BoucleGeneree.distanceParDefaut),
                               pastille: String(localized: "Depuis ta position"),
                               trace: HZMiniatureDeSortie.normaliser(BoucleGeneree.apercu) ?? [],
                               nom: String(localized: "Créer une boucle")) { ouvrirLaBoucle() }
            Text(String(localized: "Une boucle rien que pour toi"))
                .hzTexte(.c17, .gras)
                .foregroundStyle(HZCouleur.encre)
                .padding(.top, HZExplorer.sousLaCarte)
            Text(String(localized: "De \(BoucleGeneree.plusCourteKm) à \(BoucleGeneree.plusLongueKm) km, par les rues, départ et arrivée où tu es."))
                .hzTexte(.c14, .medium)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .padding(.top, HZExplorer.sousLeNomDeLaCarte)
        }
    }

    /// Sous un itinéraire en vedette : la boucle reste à un geste, pour qui n'a pas envie de celui-là.
    private var ligneDeLaBoucle: some View {
        Button(action: ouvrirLaBoucle) {
            HZLigneDeListe(titre: String(localized: "Créer une boucle"),
                           sousTitre: String(localized: "De \(BoucleGeneree.plusCourteKm) à \(BoucleGeneree.plusLongueKm) km, depuis ta position"),
                           marge: HZMesuresDeLigne.margeDeDestination, filet: false) {
                HZIcone(dessin: .itineraire, cote: HZProfil.coteDeLIconeDeDestination, couleur: HZCouleur.encre)
                    .frame(width: HZProfil.disqueDeDestination, height: HZProfil.disqueDeDestination)
                    .background(HZCouleur.surfaceClaire, in: Circle())
            } queue: {
                HZChevron()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// LA BOURSE AUX DOSSARDS, à un geste : une course complète n'est pas forcément perdue.
    private var ligneDesDossards: some View {
        Button {
            Haptics.selection()
            filtre = .dossards
        } label: {
            HZLigneDeListe(titre: String(localized: "Bourse aux dossards"),
                           sousTitre: String(localized: "Une course complète ? Cède ou trouve un dossard."),
                           marge: HZMesuresDeLigne.margeDeDestination, filet: false) {
                HZIcone(dessin: .drapeau, cote: HZProfil.coteDeLIconeDeDestination, couleur: HZCouleur.encre)
                    .frame(width: HZProfil.disqueDeDestination, height: HZProfil.disqueDeDestination)
                    .background(HZCouleur.surfaceClaire, in: Circle())
            } queue: {
                HZChevron()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func ouvrirLaBoucle() {
        Haptics.selection()
        boucleOuverte = true
    }

    // MARK: L'itinéraire en vedette

    private func carteEnVedette(_ route: SharedRoute, hauteur: CGFloat = HZExplorer.hauteurDeLaCarte) -> some View {
        let points = route.drawableCoordinates.map { (lat: $0.latitude, lng: $0.longitude) }
        return VStack(alignment: .leading, spacing: 0) {
            HZCarteDItineraire(distance: route.distanceKm.map { Distances.km($0) } ?? "—",
                               pastille: distanceJusquA(route),
                               trace: HZMiniatureDeSortie.normaliser(points) ?? [],
                               nom: route.name, hauteur: hauteur) { itineraireOuvert = route }
            HStack(alignment: .firstTextBaseline) {
                Text(route.name).hzTexte(.c17, .gras)
                Spacer(minLength: 0)
                if let elevation = route.elevationGainM {
                    Text(elevation > 0 ? String(localized: "\(elevation) m D+") : String(localized: "Plat"))
                        .hzTexte(.c14, .semi)
                        .foregroundStyle(HZCouleur.secondaireSurClair)
                }
            }
            .foregroundStyle(HZCouleur.encre)
            .padding(.top, HZExplorer.sousLaCarte)
            if route.savesCount > 0 {
                Text(Pluriel.choisir(route.savesCount,
                                     String(localized: "Gardé par \(route.savesCount) coureur Haizo"),
                                     String(localized: "Gardé par \(route.savesCount) coureurs Haizo")))
                    .hzTexte(.c14, .medium)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .padding(.top, HZExplorer.sousLeNomDeLaCarte)
            }
        }
    }

    /// « À 400 m de toi » : la distance entre elle et le départ de l'itinéraire, quand on sait où elle est.
    private func distanceJusquA(_ route: SharedRoute) -> String? {
        guard let coordonnee = position.coordinate else { return nil }
        let metres = CLLocation(latitude: coordonnee.latitude, longitude: coordonnee.longitude)
            .distance(from: CLLocation(latitude: route.startLat, longitude: route.startLng))
        if metres < HZExplorer.metresDansUnKilometre {
            return String(localized: "À \(Int(metres.rounded())) m de toi")
        }
        return String(localized: "À \(Distances.km(metres / HZExplorer.metresDansUnKilometre)) de toi")
    }

    /// Sans position, pas d'itinéraire à proposer : on le dit, et on dit quoi faire.
    @ViewBuilder private var invitationALaPosition: some View {
        if position.isRefused {
            HZBoutonPilule(libelle: String(localized: "Localisation refusée · Activer"), dessin: nil,
                           hauteur: .petite, fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        } else if position.releveEchoue {
            VStack(alignment: .leading, spacing: 0) {
                message(String(localized: "On n'a pas réussi à savoir où tu es. Sans position, pas d'itinéraire autour de toi."))
                HZBoutonPilule(libelle: String(localized: "Réessayer"), hauteur: .petite,
                               fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre) {
                    position.requestPosition()
                }
            }
        } else if position.coordinate == nil {
            message(String(localized: "On cherche où tu es pour te proposer des itinéraires autour de toi."))
        } else {
            message(Accord.selon(
                f: String(localized: "Personne n'a encore partagé d'itinéraire par ici. Publie le tien après ta prochaine sortie et tu seras la première."),
                m: String(localized: "Personne n'a encore partagé d'itinéraire par ici. Publie le tien après ta prochaine sortie et tu seras le premier.")))
        }
    }

    // MARK: Les courses

    /// Une rangée de courses qui défile, sous un titre. `cle` distingue les sources du zoom : une même
    /// course peut être dans deux rangées.
    private func rangeeDeCourses(titre: String, _ liste: [RaceEvent], cle: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HZTitreDeSection(titre: titre, lien: String(localized: "Tout voir")) {
                appState.openRacesTabOnNextVisit = true
                appState.go(.club)
            }
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: HZExplorer.entreLesTuiles) {
                    ForEach(Array(liste.enumerated()), id: \.element.id) { index, course in
                        HZTuileDeCourse(entete: course.jourDeTuile,
                                        distance: course.grandeEtiquette,
                                        nom: course.name,
                                        note: course.noteDeTuile,
                                        couleur: couleur(index),
                                        discipline: HZDiscipline(discipline: course.discipline)) {
                            sourceDuZoom = "\(cle)|\(course.id)"
                            courseOuverte = course
                        }
                        .hzSourceDeZoom("\(cle)|\(course.id)", dans: zoom)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -HZEspace.marge)
            .contentMargins(.horizontal, HZEspace.marge, for: .scrollContent)
            .padding(.top, HZExplorer.sousLesCourses)
        }
    }

    /// Les trois couleurs des tuiles de course : celles de la palette d'intensité, l'une après l'autre.
    private func couleur(_ index: Int) -> Color {
        let palette = HZIntensite.allCases
        return palette[index % palette.count].couleur
    }

    /// LES COURSES D'UNE DISCIPLINE, EN AFFICHES sur deux colonnes : les mêmes tuiles de couleur que
    /// « Courses à venir » et que la liste des courses. C'était une liste de lignes grises, la seule
    /// d'Explorer à ne rien montrer ; depuis que l'accueil y mène (catégories Trail et HYROX), c'est
    /// la première chose qu'on voit en arrivant.
    private func listeDeCourses(_ liste: [RaceEvent], vide: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if liste.isEmpty {
                message(panne.map { String(localized: "Impossible de charger les courses : \($0).") } ?? vide)
                // UNE SUITE, PAS UN MUR. « Aucune course HYROX à venir » laissait la personne devant
                // une phrase, alors que l'accueil venait de l'envoyer ici. La liste de toutes les
                // courses a la recherche et « Ajouter une course » : c'est là qu'on la trouve ou qu'on
                // la crée.
                if panne == nil {
                    HZBoutonPilule(libelle: String(localized: "Chercher ou ajouter une course"), hauteur: .petite,
                                   fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre) {
                        appState.openRacesTabOnNextVisit = true
                        appState.go(.club)
                    }
                    .padding(.top, HZEspace.entreCommandes)
                }
            }
            LazyVGrid(columns: colonnesDAffiches, alignment: .leading, spacing: HZEspace.entreSections) {
                ForEach(Array(liste.enumerated()), id: \.element.id) { index, course in
                    HZTuileDeCourse(entete: course.jourDeTuile,
                                    distance: course.grandeEtiquette,
                                    nom: course.name,
                                    note: course.noteDAffiche,
                                    couleur: couleur(index),
                                    largeur: nil,
                                    discipline: HZDiscipline(discipline: course.discipline)) {
                        sourceDuZoom = "grille|\(course.id)"
                        courseOuverte = course
                    }
                    .hzSourceDeZoom("grille|\(course.id)", dans: zoom)
                }
            }
        }
    }

    private var colonnesDAffiches: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: HZEspace.entreTuiles, alignment: .top),
              count: HZHub.colonnesDAffiches)
    }

    // MARK: Les itinéraires, les clubs

    @ViewBuilder private var listeDItineraires: some View {
        if itineraires.isEmpty {
            invitationALaPosition
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(itineraires.enumerated()), id: \.element.id) { index, route in
                    Button { itineraireOuvert = route } label: {
                        HZLigneDeListe(titre: route.name, sousTitre: route.subtitleLine,
                                       marge: HZMesuresDeLigne.margeDeSortie, filet: index < itineraires.count - 1) {
                            HZVignette {
                                HZMiniatureDeSortie(points: route.drawableCoordinates.map { (lat: $0.latitude, lng: $0.longitude) })
                            }
                        } queue: {
                            HZChevron()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: La bourse aux dossards

    /// Toutes les annonces « Je cède » et « Je cherche » des courses à venir, la course la plus
    /// proche d'abord. Une ligne ouvre la page de la course, où l'on répond à l'annonce.
    @ViewBuilder private var bourseAuxDossards: some View {
        if let dossards {
            if dossards.isEmpty {
                message(String(localized: "Aucun dossard cédé ni cherché pour l'instant. Tu peux en publier un depuis la page d'une course."))
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(dossards.enumerated()), id: \.element.id) { index, annonce in
                        // Sa propre source de zoom : sans elle, la page se déployait depuis la
                        // dernière tuile touchée (`sourceDuZoom` restait celui d'avant).
                        Button {
                            sourceDuZoom = "dossard|\(annonce.id)"
                            courseOuverte = annonce.race
                        } label: {
                            HZLigneDeListe(titre: annonce.race.name,
                                           sousTitre: String(localized: "\(annonce.genre) · \(annonce.author.name) : \(annonce.text)"),
                                           marge: HZMesuresDeLigne.margeDeSortie, filet: index < dossards.count - 1) {
                                HZVignette {
                                    Text(verbatim: annonce.race.jourDeTuile)
                                        .hzTexte(.c12, .gras)
                                        .foregroundStyle(HZCouleur.blanc)
                                }
                            } queue: {
                                HZChevron()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .hzSourceDeZoom("dossard|\(annonce.id)", dans: zoom)
                    }
                }
            }
        } else if let panneDesDossards {
            message(String(localized: "Impossible de charger les dossards : \(panneDesDossards)."))
        } else {
            ProgressView()
                .tint(HZCouleur.encre)
                .frame(maxWidth: .infinity)
                .padding(.vertical, HZExplorer.attente)
                .task { await chargerLesDossards() }
        }
    }

    private func chargerLesDossards() async {
        // En démonstration, pas de serveur en face : une bourse vide, dite comme telle.
        guard !Demonstration.enCours else { dossards = []; return }
        do {
            dossards = try await service.dossards()
            panneDesDossards = nil
        } catch {
            panneDesDossards = PanneReseau.motif(pour: error)
        }
    }

    // MARK: La découverte des clubs

    private var rechercheDeClubActive: Bool {
        rechercheDeClub.trimmingCharacters(in: .whitespaces).count >= HZExplorer.caracteresMinimumDeRecherche
    }

    private var listeDeClubs: some View {
        VStack(alignment: .leading, spacing: HZEspace.sousUnTitre) {
            HZChampDeRecherche(invite: String(localized: "Chercher un club par son nom"),
                               texte: $rechercheDeClub, enRecherche: rechercheEnCours)
            if rechercheDeClubActive {
                resultatsDeRecherche
            } else {
                clubsProposes
            }
            // L'entrée d'un club sur code : il n'est dans aucune liste, on y arrive avec son code.
            ClubLigneDuCode { codeOuvert = true }
                .padding(.top, HZEspace.entreTuiles)
        }
    }

    /// Ce que la recherche a trouvé : des cartes, ou une phrase qui dit pourquoi il n'y en a pas.
    @ViewBuilder private var resultatsDeRecherche: some View {
        if let panneDeRecherche {
            message(panneDeRecherche)
        } else if !rechercheEnCours && clubsTrouves.isEmpty {
            message(String(localized: "Aucun club ne porte ce nom. Un club sur code ne se trouve pas ainsi : entre son code."))
        } else {
            cartesDeClubs(clubsTrouves)
        }
    }

    /// Les clubs proposés sans rien taper : ceux qui bougent. Une panne se dit et se relance ; une liste
    /// vide dit quoi faire.
    @ViewBuilder private var clubsProposes: some View {
        if let panneDesClubs {
            VStack(alignment: .leading, spacing: HZEspace.sousUnTitre) {
                message(String(localized: "Impossible de charger les clubs : \(panneDesClubs)."))
                HZBoutonPilule(libelle: String(localized: "Réessayer"), hauteur: .petite,
                               fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre) {
                    Task { await rechargerLesClubs() }
                }
            }
        } else if clubs.isEmpty {
            message(String(localized: "Aucun club à te proposer pour l'instant. Cherche le tien par son nom, ou entre son code."))
        } else {
            HZTitreDeSection(titre: String(localized: "Clubs à rejoindre"))
                .padding(.top, HZClubs.sousLaRecherche)
            cartesDeClubs(clubs)
        }
    }

    private func cartesDeClubs(_ liste: [ClubSearchResult]) -> some View {
        LazyVStack(spacing: HZEspace.entreTuiles) {
            ForEach(liste) { club in
                HZCarteDeDecouverte(nom: club.name,
                                    detail: ClubLigne.detail(ville: club.city, membres: club.memberCount),
                                    mode: club.mode, demandeEnvoyee: club.requestPending == true,
                                    couleur: HZIntensite.pourClub(id: club.id).couleur) {
                    ficheOuverte = ClubFicheOuverte(club)
                }
            }
        }
    }

    /// La recherche par nom, à la frappe mais pas à chaque lettre : la même temporisation que la
    /// recherche du Club.
    private func chercherUnClub(_ texte: String) {
        tacheDeRecherche?.cancel()
        let propre = texte.trimmingCharacters(in: .whitespaces)
        guard propre.count >= HZExplorer.caracteresMinimumDeRecherche else {
            clubsTrouves = []
            panneDeRecherche = nil
            rechercheEnCours = false
            return
        }
        rechercheEnCours = true
        panneDeRecherche = nil
        tacheDeRecherche = Task {
            try? await Task.sleep(for: .milliseconds(HZExplorer.attenteAvantLaRecherche))
            guard !Task.isCancelled else { return }
            do {
                let trouves = try await service.searchClubs(query: propre)
                guard !Task.isCancelled else { return }
                clubsTrouves = trouves
            } catch {
                guard !Task.isCancelled else { return }
                clubsTrouves = []
                panneDeRecherche = ClubAdhesionErreur.phrase(pour: error)
            }
            rechercheEnCours = false
        }
    }

    /// Une adhésion faite depuis une fiche : on va dans le club, qui se relit.
    /// LE CLUB D'UN LIEN : sa fiche, avec « Rejoindre ». Lu une fois, puis effacé.
    ///
    /// Un club sur code ne montre pas sa fiche sans son code (le serveur répond 404) : on ouvre
    /// alors la saisie du code, et on dit pourquoi.
    private func ouvrirLeClubDuLien() {
        guard let identifiant = appState.clubIdDepuisUnLien else { return }
        filtre = .clubs
        // Pas encore connectée (elle vient peut-être d'installer l'app par ce lien) : le lien
        // attend la connexion, et la fiche s'ouvrira à ce moment-là.
        guard appState.auth.isSignedIn else {
            appState.toast(String(localized: "Connecte-toi pour rejoindre ce club."))
            return
        }
        appState.clubIdDepuisUnLien = nil
        Task {
            do {
                let fiche = try await service.clubPreview(id: identifiant)
                ficheOuverte = ClubFicheOuverte(fiche, code: nil)
            } catch ClubServiceError.badResponse(let statut, _) where statut == HZHub.introuvable {
                codeOuvert = true
                appState.toast(String(localized: "Ce club se rejoint avec un code. Demande-le à qui t'a envoyé le lien."))
            } catch {
                appState.toast(PanneReseau.phrase(pour: error))
            }
        }
    }

    private func apresAdhesion() async {
        Analytics.shared.track(.clubJoined)
        appState.cachedClubBoard = nil
        appState.go(.club)
    }

    private func message(_ texte: String) -> some View {
        Text(texte)
            .hzParagraphe(.c14, .medium, interligne: HZLive.interligne)
            .foregroundStyle(HZCouleur.secondaireSurClair)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, HZEspace.groupe)
    }

    // MARK: - Chargement

    private func charger() async {
        panne = nil
        // EN DÉMONSTRATION, LE CACHE EST TOUT : il n'y a pas de serveur en face d'un simulateur, et les
        // trois appels prendraient un 401. `CaptureSeed` a tout posé.
        if Demonstration.enCours {
            itineraires = appState.cachedExplorerRoutes ?? []
            courses = appState.cachedUpcomingRaces ?? []
            mesCourses = [appState.cachedNextRace].compactMap { $0 }
            coursesDeRoute = courses.filter { $0.discipline == "run" }
            coursesDeTrail = courses.filter { $0.discipline == "trail" }
            coursesHyrox = courses.filter { $0.discipline == "hyrox" }
            coursesDeTriathlon = courses.filter { $0.discipline == "triathlon" }
            clubs = appState.cachedSuggestedClubs ?? []
            enChargement = false
            return
        }
        // Les courses et les clubs ensemble : ils s'affichent ensemble.
        async let suggeres = resultatDesClubs()
        do {
            courses = try await service.upcomingRaces()
        } catch {
            panne = PanneReseau.motif(pour: error)
        }
        // Un échec ici n'est pas une panne de l'écran : la liste du filtre reste vide et dit « aucune
        // course », ce que « Courses à venir » ne contredit pas. Le serveur filtre ; s'il ignore le
        // paramètre (version plus ancienne), le tri sur l'appareil rend la liste juste quand même.
        coursesDeRoute = ((try? await service.upcomingRaces(discipline: "run")) ?? courses)
            .filter { $0.discipline == "run" }
        coursesDeTrail = ((try? await service.upcomingRaces(discipline: "trail")) ?? courses)
            .filter { $0.discipline == "trail" }
        coursesHyrox = ((try? await service.upcomingRaces(discipline: "hyrox")) ?? courses)
            .filter { $0.discipline == "hyrox" }
        coursesDeTriathlon = ((try? await service.upcomingRaces(discipline: "triathlon")) ?? courses)
            .filter { $0.discipline == "triathlon" }
        adopter(await suggeres)
        // Un échec ne coûte que la carte « Ta course » : le reste de la page n'en dépend pas.
        if let miennes = try? await service.myRaces() { mesCourses = miennes }
        enChargement = false
        await chargerLesItineraires()
    }

    /// Les clubs proposés, en `Result` : la CAUSE d'un échec compte, parce que « aucun club à te
    /// proposer » et « impossible de charger les clubs » demandent deux phrases.
    private func resultatDesClubs() async -> Result<[ClubSearchResult], Error> {
        do { return .success(try await service.fetchSuggestedClubs()) } catch { return .failure(error) }
    }

    private func adopter(_ resultat: Result<[ClubSearchResult], Error>) {
        switch resultat {
        case .success(let proposes):
            clubs = proposes
            panneDesClubs = nil
        case .failure(let erreur):
            clubs = []
            panneDesClubs = PanneReseau.motif(pour: erreur)
        }
    }

    private func rechargerLesClubs() async {
        panneDesClubs = nil
        adopter(await resultatDesClubs())
    }

    /// Les itinéraires autour d'elle, les plus gardés d'abord : enregistrer un itinéraire veut dire
    /// « j'ai l'intention de le courir », là où un « j'aime » ne coûte rien.
    private func chargerLesItineraires() async {
        guard !Demonstration.enCours, let coordonnee = position.coordinate else { return }
        let demi = HZExplorer.demiCote
        let trouves = try? await service.fetchRoutesNearby(
            minLat: coordonnee.latitude - demi, maxLat: coordonnee.latitude + demi,
            minLng: coordonnee.longitude - demi, maxLng: coordonnee.longitude + demi)
        itineraires = (trouves ?? itineraires).sorted { $0.savesCount > $1.savesCount }
    }
}
