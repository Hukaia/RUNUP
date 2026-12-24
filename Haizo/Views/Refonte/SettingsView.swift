import SwiftUI
import SwiftData
import UIKit

/// LES RÉGLAGES, refaits d'après le canvas « Réglages » : une page blanche, la carte d'offre en noir,
/// puis des groupes sur la surface claire (apparence, sources, préférences, objectifs, compte).
///
/// Ils s'ouvrent en feuille depuis le profil, comme avant, et ne perdent aucun réglage : les mêmes
/// valeurs, écrites aux mêmes endroits. Ce qui change est ce qu'on voit.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    private var profile: UserProfile { appState.profile }

    @State private var showMoreSettings = false
    @State private var showPaywall = false
    @Environment(SubscriptionService.self) private var subscriptions

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HZReglages.sousLeTitre) {
                entete
                HZCarteDOffre(
                    etat: subscriptions.isSubscribed == true
                        ? String(localized: "Abonnement actif") : String(localized: "Abonnement inactif"),
                    titre: String(localized: "Haizo Plus"),
                    bouton: String(localized: "Voir l'offre")) { showPaywall = true }
                    .padding(.top, HZReglages.sousLeTitreDePage - HZReglages.sousLeTitre)

                apparence
                sources
                // Rien tant que l'état n'est pas connu : montrer le bouton puis le retirer une
                // seconde plus tard serait pire que l'attendre. Voir `EtatStrava.aMontrer`.
                if appState.auth.isSignedIn, appState.etatStrava?.aMontrer == true { ReglagesStrava() }
                preferences
                objectifs
                compte
            }
            .padding(.horizontal, HZEspace.marge)
            .padding(.top, HZReglages.hautDeFeuille)
            .padding(.bottom, HZReglages.basDePage)
        }
        .scrollIndicators(.hidden)
        .background(HZCouleur.feuille)
        .sheet(isPresented: $showMoreSettings) {
            MoreSettingsView()
                .hzFeuille(detents: [.large])
        }
        // Le refus peut avoir changé dans l'app Santé depuis la dernière fois.
        .task { appState.healthKit.relireLAutorisationDEcriture() }
        // L'état de Strava, qui décide si la section s'affiche. Avec un compte seulement.
        .task { if appState.auth.isSignedIn { await appState.rafraichirStrava() } }
        // Le bloc du cycle n'est pas dans CETTE feuille : il est derrière « Plus de réglages ».
        #if DEBUG
        .onAppear {
            if CaptureSeed.plusDeReglagesDemandes { showMoreSettings = true }
        }
        #endif
        .sheet(isPresented: $showPaywall) {
            PaywallView(subscriptions: subscriptions, onClose: { showPaywall = false })
                .hzFeuille(detents: [.large], gereSonBas: true)
        }
    }

    private var entete: some View {
        HStack {
            Text("Réglages")
                .hzAffichage(.titreDeReglages)
                .foregroundStyle(HZCouleur.encre)
            Spacer(minLength: 0)
            HZBoutonRond(dessin: .fermer, nom: String(localized: "Fermer"), diametre: .outil,
                         fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre) { dismiss() }
        }
    }

    // MARK: - Apparence

    private var apparence: some View {
        HZGroupeDeReglages(titre: String(localized: "Apparence")) {
            HZLigneDeReglage(titre: String(localized: "Mode")) {
                HZChoixADeux(premier: String(localized: "Clair"), second: String(localized: "Sombre"),
                             premierChoisi: profile.isLightMode) { selectMode(isLight: $0) }
            }
            HZLigneDeReglage(titre: String(localized: "Couleur"), filet: false) {
                HStack(spacing: HZReglages.ecartDePastilles) {
                    ForEach(HZAccent.allCases) { accent in
                        HZPastilleDeCouleur(couleur: accent.couleur,
                                            nom: accent.nom,
                                            choisie: HZAccent.courant == accent) {
                            selectAccent(accent)
                        }
                    }
                }
            }
        }
    }

    private func selectMode(isLight: Bool) {
        profile.isLightMode = isLight
        ThemeStore.shared.appliquer(isLightMode: isLight)
        appState.publishWidgetSnapshot()
    }

    /// Le choix s'écrit sous l'identifiant de l'ancien thème de même nom : `HZAccent` lit
    /// `ThemeStore`, et la sauvegarde comme le widget lisent l'identifiant.
    private func selectAccent(_ accent: HZAccent) {
        profile.accentThemeID = accent.rawValue
        ThemeStore.shared.appliquer(themeID: accent.rawValue)
        Haptics.selection()
        appState.publishWidgetSnapshot()
    }

    // MARK: - Sources de données

    /// Apple Santé et la montre. Strava a son propre groupe juste dessous (`ReglagesStrava`) depuis
    /// que l'envoi des sorties fonctionne ; Garmin reste absent tant que son intégration n'existe pas
    /// (aucune mention visible d'un service qui ne fonctionne pas).
    private var sources: some View {
        HZGroupeDeReglages(titre: String(localized: "Sources de données")) {
            HZLigneDeReglage(titre: ConnectedSource.apple.title,
                             precision: santeConnectee.wrappedValue && appState.healthKit.ecritureDesSortiesRefusee
                                ? String(localized: "L'enregistrement de tes sorties est refusé dans Santé. Pour l'autoriser : app Santé, ton profil, Apps, Haizo.")
                                : nil,
                             filet: false) {
                Toggle("", isOn: santeConnectee)
                    .labelsHidden()
                    .toggleStyle(HZStyleDInterrupteur())
                    .accessibilityLabel("Synchroniser avec Apple Santé")
            }
            taMontre
        }
    }

    /// TA MONTRE (plan des montres, étape 1) : laquelle, et ce qu'il faut activer pour que ses
    /// sorties arrivent ici. Voir `MarqueDeMontre`.
    private var taMontre: some View {
        let marque = MarqueDeMontre.depuis(profile.montre)
        return HZLigneDeReglage(titre: String(localized: "Ta montre"),
                                precision: marque?.consigne(santeConnectee: santeConnectee.wrappedValue)
                                    ?? String(localized: "Dis-nous laquelle : on te dit comment ses sorties arrivent ici."),
                                filet: false) {
            Menu {
                ForEach(MarqueDeMontre.allCases) { choix in
                    Button(choix.nom) {
                        profile.montre = choix.rawValue
                        Haptics.selection()
                        Analytics.shared.track(.montreDeclaree, ["brand": .string(choix.mesure)])
                    }
                }
            } label: {
                HStack(spacing: HZEspace.entrePilules) {
                    Text(marque?.nom ?? String(localized: "À choisir"))
                        .hzTexte(.c16, .semi)
                        .foregroundStyle(HZCouleur.encre)
                    HZChevron()
                }
            }
            .accessibilityLabel(String(localized: "Ta montre"))
        }
    }

    private var santeConnectee: Binding<Bool> {
        Binding(
            get: { profile.connectedSources.contains(.apple) },
            set: { on in
                if on {
                    profile.connectedSources.append(.apple)
                    // Une vraie panne (HealthKit indisponible) ne doit pas laisser « Apple Santé »
                    // marquée connectée en silence.
                    Task {
                        do {
                            try await appState.healthKit.requestAuthorization()
                        } catch {
                            await MainActor.run {
                                profile.connectedSources.removeAll { $0 == .apple }
                                appState.toast(String(localized: "Connexion à Apple Santé impossible, réessaie plus tard."))
                            }
                        }
                    }
                } else {
                    profile.connectedSources.removeAll { $0 == .apple }
                }
            })
    }

    // MARK: - Préférences

    /// LE CRÉNEAU HABITUEL SE CHANGE (check-up, section 3 : « le créneau n'est pas modifiable »).
    /// Il n'était demandé qu'à l'inscription, et il règle l'heure des rappels de séance et le
    /// conseil de la pluie : qui passait du soir au matin recevait ses rappels à la mauvaise heure,
    /// sans aucun moyen de le corriger. Mêmes choix et mêmes mots qu'à l'inscription.
    private var creneauHabituel: some View {
        let choix = OnboardingChoices.momentsDeLaJournee
        let actuel = OnboardingChoices.libelle(profile.preferredTimeOfDay, dans: choix)
            ?? String(localized: "À choisir")
        return HZLigneDeReglage(titre: String(localized: "Créneau habituel"),
                                precision: String(localized: "L'heure de tes rappels de séance et du conseil s'il pleut.")) {
            Menu {
                ForEach(choix, id: \.id) { moment in
                    Button(moment.label) {
                        profile.preferredTimeOfDay = moment.id
                        NotificationService.shared.rescheduleDailyReminder(for: profile)
                        Haptics.selection()
                    }
                }
            } label: {
                HStack(spacing: HZEspace.entrePilules) {
                    Text(actuel)
                        .hzTexte(.c16, .semi)
                        .foregroundStyle(HZCouleur.encre)
                    HZChevron()
                        .rotationEffect(.degrees(HZHub.quartDeTour))
                }
                .frame(minHeight: HZBoutonRond.zoneTactile)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(String(localized: "Créneau habituel : \(actuel)")))
        }
    }

    private var preferences: some View {
        HZGroupeDeReglages(titre: String(localized: "Préférences")) {
            HZLigneDeReglage(titre: String(localized: "Notifications du coach")) {
                Toggle("", isOn: notificationsDuCoach)
                    .labelsHidden()
                    .toggleStyle(HZStyleDInterrupteur())
                    .accessibilityLabel("Notifications du coach")
            }
            creneauHabituel
            HZLigneDeReglage(
                titre: String(localized: "Alertes météo"),
                precision: String(localized: "La veille au soir, quand il fera mauvais sur ta séance : pluie, orage, neige ou verglas, vent fort, chaleur ou grand froid."),
                filet: false) {
                Toggle("", isOn: alertesDePluie)
                    .labelsHidden()
                    .toggleStyle(HZStyleDInterrupteur())
                    .accessibilityLabel(String(localized: "Alertes météo"))
            }
            // ATTRIBUTION EXIGÉE PAR APPLE, pas une politesse : les conditions de WeatherKit imposent
            // la marque « Apple Weather » et un lien vers la page des sources partout où la donnée
            // météo est utilisée. L'omettre est un motif de retour de revue.
            Link(destination: URL(string: "https://weatherkit.apple.com/legal-attribution.html")!) {
                Text("Météo  Apple Weather")
                    .hzTexte(.c12, .medium)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .frame(minHeight: HZBoutonRond.zoneTactile, alignment: .leading)
            }
        }
    }

    /// Même règle que « Notifications du coach » juste en dessous : sans l'autorisation du système
    /// l'alerte de pluie ne peut pas partir (`WeatherAdviceService` s'arrête en silence), donc
    /// l'interrupteur ne reste pas allumé sur une promesse qu'il ne tiendra pas.
    private var alertesDePluie: Binding<Bool> {
        Binding(
            get: { profile.weatherAlertsEnabled },
            set: { on in
                profile.weatherAlertsEnabled = on
                guard on else {
                    // Éteinte : ce qui était programmé ne part plus.
                    NotificationService.shared.retirerLesAlertesMeteo()
                    return
                }
                Task {
                    let accordees = await NotificationService.shared.requestAuthorization()
                    if !accordees {
                        await MainActor.run {
                            profile.weatherAlertsEnabled = false
                            appState.toast(String(localized: "Notifications refusées côté iPhone : active-les dans Réglages > Haizo."))
                        }
                    }
                }
            })
    }

    private var notificationsDuCoach: Binding<Bool> {
        Binding(
            get: { profile.coachNotificationsEnabled },
            set: { on in
                profile.coachNotificationsEnabled = on
                if on {
                    Task {
                        // L'autorisation du système était ignorée : refusée, l'interrupteur restait
                        // allumé pendant que chaque programmation ne faisait rien. On reflète la
                        // réalité : il revient en arrière, et on renvoie aux Réglages de l'iPhone.
                        let granted = await NotificationService.shared.requestAuthorization()
                        if granted {
                            NotificationService.shared.rescheduleDailyReminder(for: profile)
                            appState.reprogrammerLeBilanDuDimanche()
                        } else {
                            await MainActor.run {
                                profile.coachNotificationsEnabled = false
                                appState.toast(String(localized: "Notifications refusées côté iPhone : active-les dans Réglages > Haizo."))
                            }
                        }
                    }
                } else {
                    NotificationService.shared.cancelDailyReminder()
                    NotificationService.shared.cancelInactivityReminder()
                    NotificationService.shared.cancelWeeklyRecapReminder()
                }
            })
    }

    // MARK: - Objectifs quotidiens

    /// Les deux objectifs pilotent les barres de l'accueil : les modifier change aussitôt ce qui
    /// compte comme « fait » aujourd'hui.
    private var objectifs: some View {
        HZGroupeDeReglages(titre: String(localized: "Objectifs quotidiens")) {
            HZLigneDeReglage(titre: String(localized: "Pas")) {
                HZCompteur(valeur: Int(profile.stepsGoal).formatted(),
                           nomDuMoins: String(localized: "Moins de pas"), nomDuPlus: String(localized: "Plus de pas"),
                           moins: { profile.stepsGoal = max(HZReglages.pasMin, profile.stepsGoal - HZReglages.pasDuCompteurDePas) },
                           plus: { profile.stepsGoal = min(HZReglages.pasMax, profile.stepsGoal + HZReglages.pasDuCompteurDePas) })
            }
            HZLigneDeReglage(titre: String(localized: "Calories actives"), filet: false) {
                HZCompteur(valeur: Int(profile.activeCaloriesGoal).formatted(),
                           nomDuMoins: String(localized: "Moins de calories"), nomDuPlus: String(localized: "Plus de calories"),
                           moins: { profile.activeCaloriesGoal = max(HZReglages.caloriesMin, profile.activeCaloriesGoal - HZReglages.pasDuCompteurDeCalories) },
                           plus: { profile.activeCaloriesGoal = min(HZReglages.caloriesMax, profile.activeCaloriesGoal + HZReglages.pasDuCompteurDeCalories) })
            }
        }
    }

    // MARK: - Compte et équipement

    private var compte: some View {
        HZGroupeDeReglages(titre: String(localized: "Compte et équipement")) {
            destination(String(localized: "Mes chaussures")) { dismiss(); appState.go(.shoes) }
            // Ici et pas seulement sur l'offre : qui vient de recevoir un code le cherche dans ses
            // réglages, pas derrière un verrou de fonctionnalité.
            OfferCodeButton(subscriptions: subscriptions, onOutcome: announce) {
                ligne(String(localized: "Utiliser un code promo"))
            }
            .buttonStyle(.plain)
            // Gérer, donc résilier : les cacher derrière les Réglages iOS est autorisé, les omettre
            // de l'app ne l'est pas. Le canvas n'a pas cette ligne ; elle reste pour la validation.
            Link(destination: Liens.abonnements) {
                ligne(String(localized: "Gérer mon abonnement"))
            }
            // Le résultat est toujours annoncé, comme sur l'écran d'abonnement : la ligne lançait
            // la restauration et jetait la réponse, donc rien ne disait si elle avait marché.
            destination(String(localized: "Restaurer mes achats")) {
                Task { appState.toast(await subscriptions.restore().message) }
            }
            destination(String(localized: "Plus de réglages"), filet: false) { showMoreSettings = true }
        }
    }

    private func announce(_ outcome: OfferCodeOutcome) {
        if let message = outcome.message { appState.toast(message) }
    }

    private func destination(_ titre: String, filet: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) { ligne(titre, filet: filet) }
            .buttonStyle(.plain)
    }

    private func ligne(_ titre: String, filet: Bool = true) -> some View {
        HZLigneDeReglage(titre: titre, hauteur: HZReglages.hauteurDeDestination, filet: filet) {
            HZChevron()
        }
        .contentShape(Rectangle())
    }
}
