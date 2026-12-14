import SwiftData
import SwiftUI
import CoreLocation

/// L'ACCUEIL, refait à partir des composants de la refonte.
///
/// Le canvas dessine un mardi, une séance de fractionné, un coach qui a vu qu'on avait mal dormi.
/// Rien de cela n'est écrit ici : chaque texte vient des vraies données — la séance du jour, les
/// jours du plan, les sorties enregistrées — par `AccueilModele`, qui décide de ce qu'on affiche
/// et de ce qu'on tait. Cette vue pose.
///
/// # LES ÉTATS QUE LE CANVAS NE DESSINE PAS
///
/// - **Jour de repos** : « Off », et le nom du repos. Le canvas montre ce même « Off » sur la
///   carte du plan.
/// - **Séance faite** : la pilule dit « Fait », comme celle de la carte du plan.
/// - **Le plan prévoyait du repos et on court quand même** : « Libre ».
/// - **Plan verrouillé** (Haizo Plus) : pas de semaine, pas de séance, pas de « Déplacer » ni de
///   « Semaine » ; une course libre, le coach, et l'offre en bas de feuille. L'offre garde pour
///   l'instant son ancien habillage : c'est l'un des écrans que le canvas ne dessine pas, et la
///   méthode veut qu'il soit habillé avec les mêmes composants puis montré avant d'être validé.
/// - **Récupération et choix** : ces deux phases ont leurs propres écrans, qui ne sont pas encore
///   refaits.
///
/// # CE QUE LE CANVAS RETIRE DE L'ACCUEIL
///
/// L'anneau des objectifs du jour, la carte de la semaine du programme, la ligne « demain », les
/// premiers jalons, et le bouton « + » qui ajoute une séance déjà faite. Ils ne sont plus sur cet
/// écran ; leurs destinations existent toujours. Voir PROGRESS.md.
struct AccueilView: View {
    @Environment(AppState.self) private var appState
    @Environment(SubscriptionService.self) private var subscriptions
    @Environment(\.accessibilityReduceMotion) private var reduireLeMouvement
    /// Les segments du défi pleins À L'ÉCRAN : ils se remplissent l'un après l'autre à l'ouverture
    /// (chantier « plus stylée »), jusqu'au nombre de séances faites.
    @State private var segmentsRemplis = 0
    @Query(filter: #Predicate<AppNotification> { !$0.read }) private var nonLues: [AppNotification]
    @Query private var courses: [RunRecord]
    @State private var sortieOuverte: RunRecord?
    /// La question des statistiques, pour qui s'est inscrit avant qu'elle soit posée dans
    /// l'inscription. Lue une fois : la carte se retire elle-même dès qu'on y répond.
    @State private var statistiquesARepondre = Analytics.shared.consentement == .pasDemande
    /// Ce que son ressenti changera la semaine prochaine, calculé par le moteur. Voir
    /// `AdaptivePlanEngine.apercuDuRessenti`.
    @State private var apercuDuRessenti: AdaptivePlanEngine.ApercuDuRessenti?
    /// Les courses proposées à qui suit un objectif sans date. Voir `UneCoursePourToi`.
    @State private var coursesPourToi: [RaceEvent] = []
    @State private var uneCourseMasquee = UneCoursePourToi.estMasquee()
    /// « Changer » sous le mot du coach : la question se repose, le temps d'une réponse.
    @State private var redemanderLaForme = false
    /// Les dix minutes d'un jour de repos, cochées aujourd'hui. Voir `DixMinutesDuRepos`.
    @State private var dixMinutesFaites = DixMinutesDuRepos.faitesAujourdhui()
    /// Ton quartier : le plan sombre de ta dernière sortie, son tracé dessus, derrière la séance.
    @State private var quartier: UIImage?

    init() {
        let limite = Calendar.current.date(byAdding: .weekOfYear, value: -HZAccueil.semainesDHistorique,
                                           to: .now) ?? .distantPast
        _courses = Query(filter: #Predicate<RunRecord> { $0.date >= limite },
                         sort: \RunRecord.date, order: .reverse)
    }

    private var profile: UserProfile { appState.profile }
    private var planDebloque: Bool { subscriptions.unlocks(.adaptivePlan) }

    var body: some View {
        Group {
            switch planDebloque ? profile.programPhase : .active {
            case .recovery: RecoveryView()
            case .choice: ChoiceView()
            default: page
            }
        }
    }

    // MARK: - La page

    private var page: some View {
        ScrollView {
            // La feuille REMONTE sur le haut de page d'un rayon de coin : l'accent passe derrière
            // ses coins arrondis (ils étaient blancs sur du blanc).
            VStack(alignment: .leading, spacing: -HZRayon.feuille) {
                hautDePage
                feuille
            }
        }
        .scrollIndicators(.hidden)
        // Deux moitiés de fond : le noir en haut, le blanc en bas. Un défilement qui dépasse son
        // bord — vers le haut comme vers le bas — montre alors la couleur de ce qui s'y trouve.
        .background {
            VStack(spacing: 0) {
                HZCouleur.noir
                HZCouleur.feuille
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea(edges: .top)
        .statusBarHidden()
        .sheet(item: $sortieOuverte) { course in
            RecapView(historicalRun: course)
        }
        // La première semaine seulement : c'est le moment où l'on découvre ce que l'app fait.
        // Calculé une fois par semaine et par palier, pas à chaque rendu de l'accueil.
        .task(id: "\(profile.weekNumber)-\(profile.weekTier)-\(planDebloque)") {
            apercuDuRessenti = planDebloque && profile.weekNumber == 1 && profile.programPhase == .active
                ? AdaptivePlanEngine.apercuDuRessenti(profile) : nil
        }
        .task(id: profile.goalId) { await chargerLesCoursesPourToi() }
        // LE DÉFI RELEVÉ SE FÊTE, une fois par semaine : au retour sur l'accueil après la séance qui
        // le boucle. Jamais sur une capture.
        .task(id: etatDuDefi) {
            guard let etat = etatDuDefi, !Demonstration.enCours else { return }
            let semaine = DefiDeLaSemaine.identifiant(semaine: profile.weekNumber,
                                                       debutDuProgramme: profile.programStartDate)
            guard DefiDeLaSemaine.doitFeter(etat, semaine: semaine) else { return }
            DefiDeLaSemaine.noterFete(semaine: semaine)
            Haptics.success()
            appState.toast(String(localized: "Défi de la semaine relevé. Bravo !"))
        }
        .task(id: etatDuDefi?.faites) { await remplirLesSegments() }
    }

    /// Les segments du défi se remplissent un par un, ou d'un coup si le téléphone demande moins de
    /// mouvement (ou sur une capture, qui doit montrer l'état final).
    private func remplirLesSegments() async {
        let faites = etatDuDefi?.faites ?? 0
        guard faites > 0, !reduireLeMouvement, !Demonstration.enCours else {
            segmentsRemplis = faites
            return
        }
        segmentsRemplis = 0
        for rang in 1...faites {
            try? await Task.sleep(for: HZMouvement.ecartDesSegments)
            guard !Task.isCancelled else { return }
            segmentsRemplis = rang
        }
    }

    // MARK: - Le haut, sur le noir

    private var hautDePage: some View {
        VStack(alignment: .leading, spacing: 0) {
            entete
            if let jours = semaine {
                semaineEnPoints(jours)
            }
            if questionDuMatinPosee {
                questionDuMatin
            }
            seance
            if let mot = motDuCoachDuMatin, !questionDuMatinPosee {
                motDuMatin(mot)
            }
            actions
        }
        .padding(.top, HZEspace.haut)
        .padding(.bottom, HZRayon.feuille)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                HZCouleur.noir
                if let quartier {
                    Image(uiImage: quartier)
                        .resizable()
                        .scaledToFill()
                        .accessibilityHidden(true)
                }
            }
            .clipped()
        }
        .task(id: derniereSortieTracee.map { Int($0.date.timeIntervalSince1970) }) { await dessinerLeQuartier() }
    }

    // MARK: - Ton quartier

    /// La dernière sortie qui a un tracé, parmi celles que l'accueil lit déjà.
    private var derniereSortieTracee: RunRecord? {
        courses.first { $0.route.count > 1 }
    }

    /// Le plan éteint autour de la dernière sortie, voilé pour que le très grand chiffre s'y lise,
    /// et son tracé à l'accent. Sur ce téléphone seulement : rien n'est partagé. Sans sortie
    /// tracée, le noir.
    private func dessinerLeQuartier() async {
        guard let course = derniereSortieTracee else {
            quartier = nil
            return
        }
        let trace = VuesDuCiel.Trace(points: course.route.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) },
                                     couleur: UIColor(HZCouleur.accent), lisere: UIColor(HZCouleur.noir),
                                     epaisseur: HZCiel.traitDuQuartier)
        let image = await VuesDuCiel.traces([trace], taille: HZCiel.tailleDuQuartier,
                                            cle: "quartier|\(Int(course.date.timeIntervalSince1970))",
                                            voile: HZCiel.voileDuQuartier)
        withAnimation(HZMouvement.ecran) { quartier = image }
    }

    private var entete: some View {
        HStack(spacing: HZEspace.entreCommandes) {
            HZAvatar(initiales: AccueilModele.initiales(prenom: profile.name, nom: profile.lastName),
                     nom: String(localized: "Profil"), fond: HZCouleur.surfaceSombre) {
                appState.go(.profile)
            }
            // LA RECHERCHE MÈNE À EXPLORER, où la même question (« Où cours-tu aujourd'hui ? ») est
            // posée au-dessus des itinéraires, des courses et des clubs. Elle ouvrait la page du
            // club : un raccourci provisoire d'avant l'écran Explorer, resté en place comme celui
            // des cinq catégories plus bas.
            HZAmorceDeRecherche(invite: String(localized: "Où cours-tu aujourd'hui ?"),
                                fond: HZCouleur.surfaceSombre) {
                appState.go(.explorer)
            }
            HZBoutonRond(dessin: .cloche, nom: libelleDesNotifications, fond: HZCouleur.surfaceSombre) {
                appState.openNotifications()
            }
        }
        .padding(.horizontal, HZEspace.marge)
    }

    private var libelleDesNotifications: String {
        nonLues.isEmpty
            ? String(localized: "Notifications")
            : String(localized: "Notifications, \(nonLues.count)")
    }

    // MARK: - La semaine

    private var indexDuJour: Int {
        (Calendar.current.component(.weekday, from: Demonstration.maintenant) + HZAccueil.decalageDuLundi)
            % HZAccueil.joursParSemaine
    }

    /// Sept jours, ou rien : sans plan (verrouillé, ou pas encore généré) il n'y a pas de semaine à
    /// montrer, et sept points éteints diraient « sept jours de repos ».
    private var semaine: [(initiale: String, etat: HZEtatDeJour)]? {
        guard planDebloque, profile.weekSessions.count == HZAccueil.joursParSemaine,
              profile.weekSessions.contains(where: { ($0.session?.durationMinutes ?? 0) > 0 })
        else { return nil }
        let etats = AccueilModele.etatsDeLaSemaine(jours: profile.weekSessions, aujourdHui: indexDuJour)
        let symboles = Calendar.current.veryShortStandaloneWeekdaySymbols
        guard symboles.count == HZAccueil.joursParSemaine else { return nil }
        return etats.enumerated().map { indice, etat in
            (initiale: symboles[(indice + 1) % HZAccueil.joursParSemaine], etat: etat)
        }
    }

    private func semaineEnPoints(_ jours: [(initiale: String, etat: HZEtatDeJour)]) -> some View {
        Button {
            appState.go(.plan)
        } label: {
            HZSemaineEnPoints(jours: jours, encre: HZCouleur.secondaireSurSombre,
                              pointDeRepos: HZCouleur.pointEteint)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Voir la semaine"))
        .padding(.horizontal, HZEspace.marge)
        .padding(.top, HZAccueil.sousLesCommandes)
    }

    // MARK: - La séance du jour

    private var heroDuJour: AccueilModele.Hero {
        AccueilModele.hero(session: profile.todaySession,
                           estUnJourDeRepos: profile.isRestDayToday,
                           faiteAujourdhui: profile.seanceDoneToday,
                           titreDeLaCourseLibre: String(localized: "Course libre"))
    }

    private var seance: some View {
        let hero = heroDuJour
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(AccueilModele.dateDuJour(Demonstration.maintenant))
                    .hzTexte(.c15, .gras)
                    .foregroundStyle(HZCouleur.secondaireSurSombre)
                Spacer(minLength: 0)
                HZPilule(texte: hero.faite ? String(localized: "Fait") : String(localized: "Aujourd'hui"),
                         fond: HZCouleur.surfaceSombre)
            }
            if let prefixe = hero.prefixe {
                Text(prefixe)
                    .hzAffichage(.prefixeDeSeance)
                    .padding(.top, HZAccueil.sousLaDate)
            }
            Text(texte(du: hero.nombre))
                .hzAffichage(.seance)
                .hzVedette()
                // Le coup de mou du matin change le nombre sous les yeux : il défile, il ne saute pas.
                .contentTransition(.numericText())
                .minimumScaleFactor(HZAccueil.reductionDuNombre)
                .padding(.leading, -HZAccueil.debordDuNombre)
            Text(hero.titre)
                .hzTexte(.c20, .gras)
                .padding(.top, HZAccueil.sousLeNombre)
            if !hero.mesures.isEmpty {
                HZPilule(texte: hero.mesures.map(texte(de:)).joined(separator: " · "), style: .chiffres,
                         fond: HZCouleur.surfaceSombre)
                    .padding(.top, HZAccueil.sousLeNom)
            }
        }
        .foregroundStyle(HZCouleur.blanc)
        .padding(.horizontal, HZEspace.margeDeTitre)
        .padding(.top, HZAccueil.sousLaSemaine)
        .contentShape(Rectangle())
        .onTapGesture { appState.openSessionDetail() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Les dix minutes d'un jour de repos

    private var dixMinutesProposees: Bool {
        let demain = profile.raceDate.map { Calendar.current.isDate($0, inSameDayAs:
            Calendar.current.date(byAdding: .day, value: 1, to: Demonstration.maintenant) ?? .distantPast) } ?? false
        return planDebloque && DixMinutesDuRepos.seProposent(phase: profile.programPhase,
                                                             jourDeRepos: profile.isRestDayToday,
                                                             demainEstLaCourse: demain)
    }

    private var dixMinutes: some View {
        let programme = DixMinutesDuRepos.programme(pour: profile.goalId)
        let mouvements = DixMinutesDuRepos.mouvements(programme)
        return VStack(alignment: .leading, spacing: 0) {
            HZTitreDeSection(titre: String(localized: "Tes dix minutes du jour"))
            Text(DixMinutesDuRepos.sujet(programme))
                .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, HZEspace.sousUnTitre)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(mouvements.enumerated()), id: \.offset) { rang, mouvement in
                    HZLigneDeListe(titre: mouvement.nom, filet: rang < mouvements.count - 1) {
                        HZVignette {
                            Text(verbatim: String(rang + 1))
                                .hzTexte(.c15, .gras)
                                .foregroundStyle(HZCouleur.blanc)
                        }
                    } queue: {
                        Text(mouvement.dose)
                            .hzTexte(.c14, .medium)
                            .foregroundStyle(HZCouleur.secondaireSurClair)
                    }
                }
            }
            HZBoutonPilule(libelle: dixMinutesFaites ? String(localized: "Fait. Bon repos.") : String(localized: "C'est fait"),
                           hauteur: .petite,
                           fond: dixMinutesFaites ? HZCouleur.surfaceClaire : HZCouleur.aplat,
                           couleur: dixMinutesFaites ? HZCouleur.encre : HZCouleur.blanc,
                           etendu: true) {
                guard !dixMinutesFaites else { return }
                DixMinutesDuRepos.noterFaites()
                Haptics.success()
                withAnimation(reduireLeMouvement ? nil : HZMouvement.ressort) { dixMinutesFaites = true }
            }
            .padding(.top, HZEspace.sousUnTitre)
        }
        .padding(.top, HZEspace.entreSections)
    }

    // MARK: - Le rituel du matin

    private var questionDuMatinPosee: Bool {
        guard planDebloque else { return false }
        if redemanderLaForme { return true }
        return RituelDuMatin.doitDemander(phase: profile.programPhase,
                                          aUneSeance: !profile.isRestDayToday && profile.todaySession.durationMinutes > 0
                                              && profile.todaySession.kind != .raceDay,
                                          faite: profile.seanceDoneToday,
                                          reponse: profile.reponseDuMatin,
                                          maintenant: Demonstration.maintenant)
    }

    /// Le mot du coach après la réponse de CE jour, tant que la séance n'est pas faite.
    private var motDuCoachDuMatin: String? {
        guard planDebloque, !profile.seanceDoneToday,
              let reponse = profile.reponseDuMatin, reponse.donnee(le: Demonstration.maintenant)
        else { return nil }
        return RituelDuMatin.motDuCoach(forme: reponse.forme, effet: reponse.effet)
    }

    private var questionDuMatin: some View {
        VStack(alignment: .leading, spacing: HZAccueil.sousLaQuestion) {
            Text(String(localized: "Comment tu te sens aujourd'hui ?"))
                .hzTexte(.c20, .gras)
                .foregroundStyle(HZCouleur.blanc)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: HZAccueil.entreLesReponses) {
                reponse(.pleineForme, String(localized: "Pleine forme"))
                reponse(.caVa, String(localized: "Ça va"))
                reponse(.coupDeMou, String(localized: "Coup de mou"))
            }
        }
        .padding(.horizontal, HZEspace.margeDeTitre)
        .padding(.top, HZAccueil.sousLaSemaineLaQuestion)
        .transition(.opacity)
    }

    private func reponse(_ forme: FormeDuMatin, _ libelle: String) -> some View {
        HZBoutonPilule(libelle: libelle, hauteur: .petite,
                       fond: HZCouleur.surfaceSombre, couleur: HZCouleur.blanc, etendu: true) {
            withAnimation(reduireLeMouvement ? nil : HZMouvement.ressort) {
                appState.repondreAuMatin(forme)
                redemanderLaForme = false
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(HZAccueil.reductionDuNombre)
    }

    private func motDuMatin(_ mot: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: HZAccueil.apresLaBulle) {
            HZIcone(dessin: .bulle, cote: HZAccueil.coteDeLaBulle, couleur: HZCouleur.secondaireSurSombre)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: HZAccueil.apresLaBulle) {
                Text(mot)
                    .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                    .foregroundStyle(HZCouleur.secondaireSurSombre)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    withAnimation(reduireLeMouvement ? nil : HZMouvement.ressort) { redemanderLaForme = true }
                } label: {
                    Text(String(localized: "Changer ma réponse"))
                        .hzTexte(.c13, .gras)
                        .foregroundStyle(HZCouleur.blanc)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, HZEspace.margeDeTitre)
        .padding(.top, HZAccueil.sousLaPilule)
        .transition(.opacity)
    }

    private func texte(du nombre: AccueilModele.Nombre) -> String {
        switch nombre {
        case .valeur(let valeur): return valeur
        case .repos: return String(localized: "Off")
        case .libre: return String(localized: "Libre")
        }
    }

    private func texte(de mesure: AccueilModele.Mesure) -> String {
        switch mesure {
        case .minutes(let minutes): return String(localized: "\(minutes) min")
        case .allure(let allure): return allure + HZAccueil.uniteDAllure
        case .zone(let zone): return zone
        }
    }

    // MARK: - Les quatre actions

    private var actions: some View {
        HStack(spacing: 0) {
            HZActionAppuiLong(dessin: .lecture, libelle: String(localized: "Démarrer"), indice: {
                Haptics.selection()
                appState.toast(String(localized: "Garde le doigt appuyé pour partir"))
            }) {
                appState.startRun()
            }
            if planDebloque && appState.peutDeplacerUneSeance {
                HZAction(dessin: .deplacer, libelle: String(localized: "Déplacer"),
                         fondDeLaPastille: HZCouleur.surfaceSombre, encreDuLibelle: HZCouleur.blanc) {
                    appState.openMoveSession()
                }
            }
            HZAction(dessin: .bulle, libelle: String(localized: "Coach"),
                     fondDeLaPastille: HZCouleur.surfaceSombre, encreDuLibelle: HZCouleur.blanc) {
                appState.go(.coach)
            }
            if planDebloque {
                HZAction(dessin: .calendrier, libelle: String(localized: "Semaine"),
                         fondDeLaPastille: HZCouleur.surfaceSombre, encreDuLibelle: HZCouleur.blanc) {
                    appState.go(.plan)
                }
            }
        }
        .padding(.horizontal, HZEspace.groupe)
        .padding(.top, HZAccueil.sousLaSeance)
        .padding(.bottom, HZAccueil.sousLesActions)
    }

    // MARK: - La feuille

    private var feuille: some View {
        HZFeuille(retrait: .ample) {
            if let texte = texteDuCoach {
                HZBandeauDuCoach(texte: texte)
            }
            if dixMinutesProposees { dixMinutes }
            if let apercuDuRessenti { ressenti(apercuDuRessenti) }
            if let etatDuDefi { defi(etatDuDefi) }
            if planDebloque, profile.programPhase == .active, let debut = profile.programStartDate {
                CarteDeLAfficheDeLaCourse(debut: debut)
            }
            if !prochaines.isEmpty { laSuite }
            if !coursesPourToi.isEmpty && !uneCourseMasquee { uneCoursePourToi }
            // Jamais sur une capture : une image de l'App Store montre le produit, pas une question.
            if statistiquesARepondre && !Demonstration.enCours {
                CarteDesStatistiques { statistiquesARepondre = false }
            }
            if subscriptions.enDecouverte, let fin = Decouverte.fin() {
                decouverte(jusqua: fin)
            }
            explorer
            dernieresSorties
            if !planDebloque {
                PlusLockCard(feature: .adaptivePlan, showsFreeReminder: false)
                    .padding(.top, HZEspace.entreSections)
            }
            Color.clear.frame(height: HZAccueil.basDePage)
        }
        .frame(minHeight: HZAccueil.hauteurMiniDeLaFeuille, alignment: .top)
    }

    /// Ce que dit le coach de la séance du jour : l'ajustement qu'il y a fait s'il y en a un, sinon
    /// la raison d'être de la séance. Rien, s'il n'a rien à dire — la place reste libre plutôt que
    /// de montrer un bandeau vide.
    private var texteDuCoach: String? {
        let session = profile.todaySession
        // UNE SÉANCE MANQUÉE SE DIT, SANS REPROCHE (chantier 6 du check-up). Elle passe avant
        // l'étiquette de niveau, qui ne change pas d'un jour à l'autre, mais pas avant un
        // allègement du coach ou une semaine de reprise, qui expliquent la séance du jour.
        let ajusteeParLeCoach = session.adjustment.map { $0 != String(localized: "Niveau \(profile.weekTier)") } ?? false
        // Jamais sur une capture : la graine pose une semaine commencée le jour même, dont la
        // veille n'est pas faite, et l'image de l'App Store montrerait un reproche qui n'en est pas un.
        if !ajusteeParLeCoach && !Demonstration.enCours && AdaptivePlanEngine.seanceManqueeHier(profile) {
            return String(localized: "Pas de séance hier : on ne la rattrape pas, la semaine continue.")
        }
        // « NIVEAU 2 » SEUL NE DIT RIEN. La carte affichait l'étiquette de l'ajustement telle quelle,
        // deux mots dans un bandeau du coach. Elle dit maintenant la même phrase que la fiche de
        // la séance : qui a ajusté, à quoi, et d'après quoi.
        // Seulement pour l'étiquette de niveau : un allègement du coach arrive déjà en phrase entière
        // (« Tu as peu dormi… »), et s'affiche tel quel.
        if let ajustement = session.adjustment {
            if ajustement == String(localized: "Niveau \(profile.weekTier)") {
                // L'étiquette ne se coupe pas : « Niveau » en fin de ligne et « 2 » seul à la suivante,
                // c'est ce que la première capture de cette phrase montrait. Les guillemets non plus.
                // ET LA PHRASE EST PLUS COURTE QUE CELLE DE LA FICHE : une fois l'étiquette insécable,
                // la phrase entière prenait trois lignes au lieu de deux, et ces 19 points repoussaient
                // les libellés des catégories derrière la barre flottante sur un écran de 6,1 pouces.
                let insecable = HZAccueil.espaceInsecable
                let etiquette = ajustement.replacingOccurrences(of: " ", with: insecable)
                // LA PREMIÈRE SEMAINE N'A PAS DE SEMAINE PASSÉE (chantier 4 du check-up). Le palier
                // de départ vient des réponses de l'inscription ; dire « d'après ta forme de la
                // semaine passée » dès le premier jour était faux.
                let estLaPremiereSemaine = profile.weekNumber == 1
                let phrase = estLaPremiereSemaine
                    ? String(localized: "Point de départ : « \(etiquette) », d'après tes réponses à l'inscription.")
                    : String(localized: "Semaine ajustée à « \(etiquette) » d'après ta forme de la semaine passée.")
                return phrase
                    .replacingOccurrences(of: "« ", with: "«" + insecable)
                    .replacingOccurrences(of: " »", with: insecable + "»")
            }
            return String(localized: String.LocalizationValue(ajustement))
        }
        // LA RAISON D'UNE SÉANCE ADAPTÉE (chantier 2 du check-up). Blessure, cycle, relief absent,
        // allègement du jour : le moteur l'écrivait dans `adaptationNote`, et aucun écran ne
        // l'affichait. La séance d'une coureuse au genou douloureux changeait sans un mot.
        if let note = session.adaptationNote {
            return String(localized: String.LocalizationValue(note))
        }
        return PourquoiCetteSeance.phrase(pour: profile, session: session,
                                          estUnJourDeRepos: profile.isRestDayToday)
    }

    // MARK: - Le ressenti

    /// « TON PLAN S'ADAPTE », MONTRÉ ET PLUS SEULEMENT DIT (chantier 4 du check-up). Les minutes
    /// sont celles que le moteur produira vraiment la semaine prochaine selon son ressenti.
    private func ressenti(_ a: AdaptivePlanEngine.ApercuDuRessenti) -> some View {
        VStack(alignment: .leading, spacing: HZEspace.entreCommandes) {
            HZTitreDeSection(titre: String(localized: "Ton plan suit ton ressenti"))
            Text(phraseDuRessenti(a))
                .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, HZEspace.entreSections)
    }

    private func phraseDuRessenti(_ a: AdaptivePlanEngine.ApercuDuRessenti) -> String {
        if a.tropDur == a.commePrevu {
            return String(localized: "Après chaque séance, dis comment c'était. Bien passé : ta semaine prochaine monte de \(a.commePrevu) à \(a.bienPasse) min. Trop dur : elle reste à \(a.commePrevu) min.")
        }
        if a.bienPasse == a.commePrevu {
            return String(localized: "Après chaque séance, dis comment c'était. Trop dur : ta semaine prochaine descend de \(a.commePrevu) à \(a.tropDur) min.")
        }
        return String(localized: "Après chaque séance, dis comment c'était. Trop dur : ta semaine prochaine descend à \(a.tropDur) min. Bien passé : elle monte à \(a.bienPasse) min.")
    }

    // MARK: - La découverte

    /// LES TROIS JOURS OÙ LE PLAN COMPLET EST OUVERT, dits sur l'accueil (chantier 3 du check-up).
    /// Ce qui arrive à la fin ne doit pas être une surprise : la date, et ce que Haizo Plus garde.
    private func decouverte(jusqua fin: Date) -> some View {
        VStack(alignment: .leading, spacing: HZEspace.entreCommandes) {
            HZTitreDeSection(titre: String(localized: "Ton plan complet est ouvert"))
            Text("Jusqu'au \(fin.formatted(.dateTime.weekday(.wide).day().month(.wide))). Ensuite, Haizo Plus garde ton plan qui s'adapte, avec le coach.")
                .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
            HZBoutonPilule(libelle: String(localized: "Voir l'offre"), hauteur: .moyenne,
                           fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre) {
                appState.plusPrompt = .adaptivePlan
            }
        }
        .padding(.top, HZEspace.entreSections)
    }

    // MARK: - La suite

    private var prochaines: [AccueilModele.Prochaine] {
        guard planDebloque else { return [] }
        return AccueilModele.prochaines(jours: profile.weekSessions, aujourdHui: indexDuJour,
                                        nomsDesJours: DayStatus.fullNames)
    }

    private var laSuite: some View {
        VStack(alignment: .leading, spacing: 0) {
            HZTitreDeSection(titre: String(localized: "La suite"), lien: String(localized: "Ma semaine")) {
                appState.go(.plan)
            }
            .padding(.top, HZEspace.entreSections)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: HZEspace.entreTuiles) {
                    ForEach(prochaines) { prochaine in
                        Button {
                            // Le Plan s'ouvre sur LE JOUR TOUCHÉ. Il s'ouvrait sur aujourd'hui :
                            // on touchait « jeudi » et il fallait le rechercher dans la rangée.
                            appState.ouvrirLePlan(sur: prochaine.id)
                        } label: {
                            tuile(prochaine)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.trailing, -HZEspace.marge)
            .padding(.top, HZEspace.sousUnTitre)
        }
    }

    private func tuile(_ prochaine: AccueilModele.Prochaine) -> some View {
        let intensite = AccueilModele.intensite(de: prochaine.famille)
        return HZTuileLegendee(
            libelle: prochaine.jour,
            valeur: prochaine.duree,
            titre: prochaine.titre,
            precision: precision(de: prochaine),
            fond: intensite?.couleur ?? HZCouleur.surfaceSombre,
            encreDuLibelle: HZCouleur.blanc,
            graisseDuLibelle: .semi)
    }

    private func precision(de prochaine: AccueilModele.Prochaine) -> String {
        let famille = libelle(de: prochaine.famille)
        return prochaine.zone.isEmpty ? famille : famille + " · " + prochaine.zone
    }

    private func libelle(de famille: SessionFamily) -> String {
        switch famille {
        case .rest: return String(localized: "Repos")
        case .recovery: return String(localized: "Récupération")
        case .endurance: return String(localized: "Endurance")
        case .longRun: return String(localized: "Sortie longue")
        case .tempo: return String(localized: "Seuil")
        case .intervals: return String(localized: "Fractionné")
        case .functional: return String(localized: "Renforcement")
        }
    }

    // MARK: - Explorer

    private var explorer: some View {
        VStack(alignment: .leading, spacing: 0) {
            HZTitreDeSection(titre: String(localized: "Les courses"))
                .padding(.top, HZAccueil.avantUneSectionBasse)
            // CHAQUE CATÉGORIE MÈNE À CE QU'ELLE NOMME. Les cinq menaient au hub du Club, un raccourci
            // provisoire d'avant l'écran Explorer, resté en place : « HYROX » ouvrait la page d'un club.
            // Route, Trail, HYROX et Clubs ouvrent Explorer sur leur filtre ; Courses ouvre la liste des
            // courses, celle que « Tout voir » ouvre déjà depuis Explorer.
            HStack(spacing: 0) {
                HZCategorie(dessin: .route, libelle: String(localized: "Route"), discipline: .route) { appState.ouvrirExplorer(.route) }
                HZCategorie(dessin: .relief, libelle: String(localized: "Trail"), discipline: .trail) { appState.ouvrirExplorer(.trail) }
                // LE TRIATHLON À LA PLACE DES CLUBS (chantier A du plan pratique) : les quatre
                // disciplines, puis le calendrier. Les clubs se rejoignent depuis la Communauté.
                HZCategorie(dessin: .vagues, libelle: String(localized: "Triathlon"), discipline: .triathlon) { appState.ouvrirExplorer(.triathlon) }
                HZCategorie(dessin: .haltere, libelle: String(localized: "HYROX"), discipline: .hyrox) { appState.ouvrirExplorer(.hyrox) }
                HZCategorie(dessin: .drapeau, libelle: String(localized: "Courses")) {
                    appState.openRacesTabOnNextVisit = true
                    appState.go(.club)
                }
            }
            .padding(.top, HZEspace.sousUnTitre)
        }
    }

    // MARK: - Le défi de la semaine

    /// Seulement pour un programme en cours et débloqué, et une semaine qui a des séances.
    private var etatDuDefi: DefiDeLaSemaine.Etat? {
        guard planDebloque, profile.programPhase == .active else { return nil }
        let bilan = AdaptivePlanEngine.bilanDeLaSemaine(profile)
        guard bilan.prevues > 0 else { return nil }
        return DefiDeLaSemaine.Etat(faites: bilan.faites, prevues: bilan.prevues)
    }

    private func defi(_ etat: DefiDeLaSemaine.Etat) -> some View {
        VStack(alignment: .leading, spacing: HZEspace.sousUnTitre) {
            HZTitreDeSection(titre: etat.releve ? String(localized: "Défi relevé")
                                                : String(localized: "Défi de la semaine"))
            // Un segment par séance, plein quand elle est faite.
            HZSegments(total: etat.prevues, courant: min(segmentsRemplis, etat.faites) - 1)
                .animation(HZMouvement.respecter(reduireLeMouvement, HZMouvement.ressort), value: segmentsRemplis)
                .accessibilityHidden(true)
            Text(DefiDeLaSemaine.phrase(etat))
                .hzParagraphe(.c14, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .padding(.top, HZAccueil.avantUneSectionBasse)
    }

    // MARK: - Une course pour toi

    private var uneCoursePourToi: some View {
        VStack(alignment: .leading, spacing: HZEspace.entreTuiles) {
            HZTitreDeSection(titre: String(localized: "Une course pour toi"),
                             lien: String(localized: "Le calendrier")) {
                appState.allerALOnglet(.explorer)
            }
            Text("Un dossard donne un cap à l'entraînement. Celles-ci sont à ta portée, avec le temps de t'y préparer : ton programme se calera dessus.")
                .hzParagraphe(.c14, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: HZExplorer.entreLesTuiles) {
                    ForEach(Array(coursesPourToi.enumerated()), id: \.element.id) { index, course in
                        HZTuileDeCourse(mois: course.moisAffiche,
                                        distance: UneCoursePourToi.formatPropose(course, niveau: profile.level)
                                            .map { Distances.valeur($0) } ?? course.grandeEtiquette,
                                        nom: course.name,
                                        note: UneCoursePourToi.semainesAvant(course).map {
                                            String(localized: "Dans \($0) semaines")
                                        },
                                        couleur: HZIntensite.allCases[index % HZIntensite.allCases.count].couleur,
                                        discipline: HZDiscipline(discipline: course.discipline)) {
                            Analytics.shared.track(.courseProposeeOuverte, ["from": .string("home")])
                            appState.ouvrirLaCourse(course)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            Button {
                UneCoursePourToi.masquer()
                withAnimation { uneCourseMasquee = true }
            } label: {
                Text("Pas maintenant")
                    .hzTexte(.c13, .semi)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .frame(minHeight: HZBoutonRond.zoneTactile)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, HZAccueil.avantUneSectionBasse)
    }


    /// Seulement pour un objectif sans date, un compte connecté (le calendrier en demande un), et
    /// tant que « Pas maintenant » n'a pas été touché ces trente derniers jours.
    private func chargerLesCoursesPourToi() async {
        guard UneCoursePourToi.concerne(profile.goalId), !uneCourseMasquee else {
            coursesPourToi = []
            return
        }
        let candidates: [RaceEvent]
        if Demonstration.enCours {
            candidates = appState.cachedUpcomingRaces ?? []
        } else {
            guard appState.auth.isSignedIn else { return }
            candidates = (try? await ClubService(auth: appState.auth).upcomingRaces(discipline: "run")) ?? []
        }
        coursesPourToi = UneCoursePourToi.choisir(parmi: candidates, niveau: profile.level)
    }

    // MARK: - Dernières sorties

    private var dernieres: [RunRecord] {
        Array(courses.prefix(HZAccueil.sortiesAffichees))
    }

    private var dernieresSorties: some View {
        VStack(alignment: .leading, spacing: 0) {
            HZTitreDeSection(titre: String(localized: "Dernières sorties"),
                             lien: String(localized: "Tout voir")) {
                // L'historique, et non les Stats : « Tout voir » sous deux sorties promet la liste
                // des sorties. Son retour ramène ici (`AppState.retour`).
                appState.go(.history)
            }
            .padding(.top, HZAccueil.avantUneSectionBasse)
            if dernieres.isEmpty {
                Text(String(localized: "Tes sorties apparaîtront ici."))
                    .hzTexte(.c14, .medium)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .padding(.top, HZEspace.sousUnTitre)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(dernieres) { course in
                        ligne(course, derniere: course.persistentModelID == dernieres.last?.persistentModelID)
                    }
                }
                .padding(.top, HZAccueil.sousLeTitreDesSorties)
            }
        }
    }

    private func ligne(_ course: RunRecord, derniere: Bool) -> some View {
        Button {
            sortieOuverte = course
        } label: {
            HZLigneDeListe(titre: course.titreAffiche,
                           sousTitre: AccueilModele.dateCourte(course.date),
                           filet: !derniere) {
                HZVignette {
                    HZMiniatureDeSortie(points: course.route.map { (lat: $0.lat, lng: $0.lng) })
                }
            } queue: {
                HZValeurDeLigne(valeur: String(format: "%.1f km", locale: .current, course.distanceKm),
                                precision: precision(de: course))
            }
        }
        .buttonStyle(.plain)
    }

    /// L'allure d'une course à pied, la durée pour le reste : une sortie de vélo n'a pas d'allure
    /// au kilomètre, et « — /km » serait faux.
    private func precision(de course: RunRecord) -> String {
        if course.discipline.rythme == .allureParKm,
           let allure = AccueilModele.allureValide(course.avgPace) {
            return allure + HZAccueil.uniteDAllure
        }
        return PaceModel.formatDuration(Double(course.durationSeconds))
    }
}
