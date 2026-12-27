import Foundation
import UIKit
import UserNotifications

/// Local (on-device) reminders — the daily session nudge — plus real APNs push (a club-mate's
/// kudos or activity landing while the app isn't open) once signed in. Both share the same
/// `UNUserNotificationCenter` authorization prompt and the same delegate, so from the user's side
/// it's one permission and one place notifications show up; only the *source* differs (this
/// device's clock vs. Haizo's backend).
final class NotificationService: NSObject {
    static let shared = NotificationService()
    private let center = UNUserNotificationCenter.current()
    private static let inactivityReminderID = "haizo.inactivity-reminder"
    private static let weeklyRecapReminderID = "haizo.weekly-recap-reminder"
    /// Dans `userInfo` : cette notification du dimanche est le rendez-vous, pas le bilan.
    private static let cleDuRendezVous = "rendezVous"
    private static let deviceTokenDefaultsKey = "haizo.apns-device-token-hex"
    private static let baseURL = URL(string: "https://runup-nu.vercel.app")!

    /// The device's real APNs token (hex-encoded), once the OS has handed one back — persisted so
    /// it survives relaunches and can be (re-)sent to the backend as soon as she's signed in, even
    /// if that happens well after the token itself was granted (push permission is asked during
    /// onboarding, an account is only ever created later, from Club).
    private(set) var deviceTokenHex: String? {
        didSet { UserDefaults.standard.set(deviceTokenHex, forKey: Self.deviceTokenDefaultsKey) }
    }

    private override init() {
        deviceTokenHex = UserDefaults.standard.string(forKey: Self.deviceTokenDefaultsKey)
        super.init()
        center.delegate = self
        // LES TROIS RÉPONSES DU RITUEL DU MATIN, sur le rappel de séance. Voir `RituelDuMatin`.
        let reponses: [(FormeDuMatin, String)] = [
            (.pleineForme, String(localized: "Pleine forme")),
            (.caVa, String(localized: "Ça va")),
            (.coupDeMou, String(localized: "Coup de mou")),
        ]
        center.setNotificationCategories([
            UNNotificationCategory(
                identifier: RituelDuMatin.categorieDeNotification,
                actions: reponses.map { forme, libelle in
                    UNNotificationAction(identifier: RituelDuMatin.identifiantDAction(forme),
                                         title: libelle, options: [.foreground])
                },
                intentIdentifiers: [],
                options: []
            )
        ])
    }

    /// Call when the user turns "Notifications du coach" on in Profil (or once at the end of
    /// onboarding) — the local system prompt only ever shows once per install, so later calls are
    /// harmless no-ops. Also kicks off real APNs registration on success: local reminders and
    /// remote push share one authorization, no separate prompt for the latter.
    @discardableResult
    func requestAuthorization() async -> Bool {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if granted {
            await MainActor.run { UIApplication.shared.registerForRemoteNotifications() }
        }
        return granted
    }

    /// Called by `AppDelegate` once the OS hands back a real APNs token. Stores it locally and, if
    /// she already has an account, registers it with the backend right away — otherwise
    /// `sendPendingDeviceTokenIfSignedIn()` picks it up the moment she signs in.
    func handleDeviceToken(_ data: Data) {
        deviceTokenHex = data.map { String(format: "%02x", $0) }.joined()
        Task { await sendPendingDeviceTokenIfSignedIn() }
    }

    /// Registers whatever device token is on hand with the backend — call right after a successful
    /// sign-in (a token obtained during onboarding, before any account existed, would otherwise
    /// never make it to the server) and from `handleDeviceToken` for the common case where she's
    /// already signed in when a (re-)issued token arrives.
    func sendPendingDeviceTokenIfSignedIn() async {
        guard let deviceTokenHex, let authToken = KeychainService.loadToken() else { return }
        var request = URLRequest(url: Self.baseURL.appending(path: "api/notifications/register"))
        request.timeoutInterval = Delais.arrierePlan
        request.httpMethod = "POST"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["deviceToken": deviceTokenHex, "platform": "ios"])
        _ = try? await URLSession.shared.data(for: request)
    }

    /// Detaches this device from the account — the auth token is passed in (not re-read from the
    /// Keychain) because sign-out deletes the Keychain entry synchronously while this runs as a
    /// fire-and-forget Task; without it, someone signing out on a shared device kept receiving
    /// the old account's club pushes indefinitely.
    func unregisterDeviceToken(authToken: String) async {
        guard let deviceTokenHex else { return }
        var request = URLRequest(url: Self.baseURL.appending(path: "api/notifications/unregister"))
        request.timeoutInterval = Delais.arrierePlan
        request.httpMethod = "POST"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["deviceToken": deviceTokenHex])
        _ = try? await URLSession.shared.data(for: request)
    }

    /// Reprogramme les rappels de séance de la semaine en cours : un par jour de séance qui reste,
    /// à l'heure du créneau déclaré (voir `RappelsDeSeance`). À appeler dès que le programme ou le
    /// profil a pu changer (retour au premier plan, fin de l'inscription, séance enregistrée).
    ///
    /// Rien si les notifications du coach sont coupées ou s'il n'y a pas de programme actif. Une
    /// séance faite, un jour de repos, une heure déjà passée n'ont jamais de rappel.
    func rescheduleDailyReminder(for profile: UserProfile) {
        let actif = profile.coachNotificationsEnabled && profile.programPhase == .active
        let rappels = actif
            ? RappelsDeSeance.aProgrammer(semaine: profile.weekSessions,
                                          preference: profile.preferredTimeOfDay, maintenant: .now)
            : []

        // Le programme fait partie de Haizo Plus. Sans abonnement, nommer la séance, sa durée et
        // son allure donne le contenu payant dans l'écran verrouillé du téléphone, et invite à
        // ouvrir une porte fermée. Le rappel reste, parce que ramener quelqu'un courir est utile
        // à tout le monde, mais il ne dit plus que ce qui lui appartient.
        //
        // `Entitlement.hasPlusCached` et non `SubscriptionService` : celui-ci est `@MainActor` et
        // vit dans l'environnement SwiftUI, hors de portée d'ici.
        let hasPlus = Entitlement.hasPlusCached

        // D'abord retirer TOUS les rappels de séance en attente, y compris l'ancien identifiant
        // unique d'avant le 3 décembre 2026, puis poser les nouveaux : dans cet ordre, et dans la
        // même suite d'appels, pour qu'un rappel périmé ne survive jamais à côté du bon.
        center.getPendingNotificationRequests { [center] enAttente in
            let anciens = enAttente.map(\.identifier).filter { $0.hasPrefix(RappelsDeSeance.prefixe) }
            center.removePendingNotificationRequests(withIdentifiers: anciens)
            guard !rappels.isEmpty else { return }
            center.getNotificationSettings { settings in
                guard settings.authorizationStatus == .authorized else { return }
                for rappel in rappels {
                    let content = UNMutableNotificationContent()
                    if hasPlus {
                        content.title = String(localized: "Séance du jour")
                        // `displayTitle` et non `title` : `title` est le libellé français interne
                        // d'une séance (voir `WorkoutSession`).
                        let sessionName = rappel.seance.displayTitle
                        content.body = String(localized: "\(sessionName) t'attend : \(rappel.seance.durationMinutes)′ à \(rappel.seance.pace)/km.")
                        // Un appui long donne les trois réponses du rituel du matin. Seulement avec
                        // le programme : c'est lui que la réponse adapte. Et seulement un jour de
                        // séance clé, comme partout ailleurs : voir `RituelDuMatin.vautLaPeine`.
                        if RituelDuMatin.estUneSeanceCle(rappel.seance) {
                            content.categoryIdentifier = RituelDuMatin.categorieDeNotification
                        }
                    } else {
                        content.title = String(localized: "Et si tu allais courir ?")
                        content.body = String(localized: "Une sortie aujourd'hui, même courte, et ta série tient.")
                    }
                    content.sound = .default
                    let trigger = UNCalendarNotificationTrigger(dateMatching: rappel.quand, repeats: false)
                    center.add(UNNotificationRequest(identifier: rappel.identifiant, content: content, trigger: trigger))
                }
            }
        }
    }

    /// Call when the user turns "Notifications du coach" off — otherwise a stale reminder could
    /// still fire after they've explicitly opted out.
    func cancelDailyReminder() {
        center.getPendingNotificationRequests { [center] enAttente in
            center.removePendingNotificationRequests(
                withIdentifiers: enAttente.map(\.identifier).filter { $0.hasPrefix(RappelsDeSeance.prefixe) })
        }
    }

    /// « ÇA FAIT UN MOMENT », TROIS JOURS APRÈS LA DERNIÈRE SORTIE, PAS APRÈS LA DERNIÈRE OUVERTURE
    /// (check-up, ligne « Notifications »). Elle était reposée à trois jours de chaque ouverture :
    /// qui ouvrait l'app tous les jours sans courir ne la recevait jamais, et qui courait sans
    /// ouvrir l'app (montre, Santé) la recevait en pleine semaine d'entraînement. Elle se compte
    /// maintenant depuis la dernière sortie enregistrée (voir `dateDeLaRelance`), et elle est
    /// reposée à chaque ouverture et après chaque sortie (`AppState.reprogrammerLaRelance`).
    /// Même réglage que le rappel de séance, sans condition de phase : le but est de revenir.
    func rescheduleInactivityReminder(for profile: UserProfile, derniereSortie: Date?, maintenant: Date = .now) {
        center.removePendingNotificationRequests(withIdentifiers: [Self.inactivityReminderID])
        guard profile.coachNotificationsEnabled else { return }
        let delai = Self.dateDeLaRelance(derniereSortie: derniereSortie, maintenant: maintenant)
            .timeIntervalSince(maintenant)

        center.getNotificationSettings { [center] settings in
            guard settings.authorizationStatus == .authorized else { return }
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Ça fait un moment…")
            content.body = String(localized: "Ton programme t'attend toujours : une petite séance aujourd'hui ?")
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(delai, 60), repeats: false)
            let request = UNNotificationRequest(identifier: Self.inactivityReminderID, content: content, trigger: trigger)
            center.add(request)
        }
    }

    static let joursAvantLaRelance = 3
    /// La relance ne tombe ni la nuit ni au petit matin : entre 8 h et 21 h.
    static let heuresDeLaRelance = 8..<21

    /// Trois jours après la dernière sortie. Si c'est déjà passé (elle n'a pas couru depuis plus
    /// de trois jours et vient d'ouvrir l'app), le lendemain à la même heure : reposée à chaque
    /// ouverture, elle part le premier jour où l'app n'est pas ouverte, une fois. Sans aucune
    /// sortie, trois jours après maintenant. Toujours ramenée dans `heuresDeLaRelance`.
    static func dateDeLaRelance(derniereSortie: Date?, maintenant: Date,
                                calendrier: Calendar = .current) -> Date {
        let reference = derniereSortie ?? maintenant
        var date = calendrier.date(byAdding: .day, value: joursAvantLaRelance, to: reference) ?? reference
        if date <= maintenant.addingTimeInterval(60) {
            date = calendrier.date(byAdding: .day, value: 1, to: maintenant) ?? maintenant
        }
        let heure = calendrier.component(.hour, from: date)
        if heure < heuresDeLaRelance.lowerBound {
            date = calendrier.date(bySettingHour: heuresDeLaRelance.lowerBound, minute: 0, second: 0, of: date) ?? date
        } else if heure >= heuresDeLaRelance.upperBound {
            let lendemain = calendrier.date(byAdding: .day, value: 1, to: date) ?? date
            date = calendrier.date(bySettingHour: heuresDeLaRelance.lowerBound, minute: 0, second: 0, of: lendemain) ?? lendemain
        }
        return date
    }

    /// Call when the user turns "Notifications du coach" off — same reasoning as `cancelDailyReminder`.
    func cancelInactivityReminder() {
        center.removePendingNotificationRequests(withIdentifiers: [Self.inactivityReminderID])
    }

    /// « Ta semaine est prête », le dimanche à 19 h — SEULEMENT si la semaine a au moins une séance
    /// (chantier 7 du check-up, voir `BilanDuDimanche`). Elle se répétait chaque dimanche sans
    /// condition. Elle est maintenant posée pour le dimanche de LA semaine en cours, une fois, et
    /// reposée à chaque retour dans l'app et après chaque séance enregistrée
    /// (`AppState.reprogrammerLeBilanDuDimanche`). Le même identifiant remplace l'ancienne
    /// notification répétée chez qui l'avait déjà.
    ///
    /// LE RENDEZ-VOUS DU DIMANCHE la remplace pour qui suit un programme avec Haizo Plus
    /// (`rendezVous`, chantiers Ladder) : à 18 h, « Ta semaine qui vient est prête », même si la
    /// semaine qui se termine n'a pas eu de séance, puisqu'elle parle de la suivante. Le même
    /// identifiant, pour qu'une seule des deux soit jamais posée. Voir `RendezVousDuDimanche`.
    func scheduleWeeklyRecapReminder(for profile: UserProfile, seancesDeLaSemaine: Int,
                                     rendezVous: Bool = false, maintenant: Date = .now) {
        center.removePendingNotificationRequests(withIdentifiers: [Self.weeklyRecapReminderID])
        if rendezVous {
            guard profile.coachNotificationsEnabled,
                  let quand = RendezVousDuDimanche.prochain(maintenant: maintenant) else { return }
            center.getNotificationSettings { [center] settings in
                guard settings.authorizationStatus == .authorized else { return }
                let content = UNMutableNotificationContent()
                content.title = String(localized: "Ta semaine qui vient t'attend")
                content.body = String(localized: "Le mot de ton coach, et tes séances de la semaine.")
                content.sound = .default
                content.userInfo = [Self.cleDuRendezVous: true]
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, quand.timeIntervalSinceNow), repeats: false)
                center.add(UNNotificationRequest(identifier: Self.weeklyRecapReminderID, content: content, trigger: trigger))
            }
            return
        }
        guard profile.coachNotificationsEnabled,
              let quand = BilanDuDimanche.quand(seancesDeLaSemaine: seancesDeLaSemaine, maintenant: maintenant) else { return }
        center.getNotificationSettings { [center] settings in
            guard settings.authorizationStatus == .authorized else { return }
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Ta semaine est prête")
            content.body = String(localized: "Distance, séances, série : le récap de ta semaine t'attend.")
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: quand, repeats: false)
            let request = UNNotificationRequest(identifier: Self.weeklyRecapReminderID, content: content, trigger: trigger)
            center.add(request)
        }
    }

    /// Call when the user turns "Notifications du coach" off — same reasoning as `cancelDailyReminder`.
    func cancelWeeklyRecapReminder() {
        center.removePendingNotificationRequests(withIdentifiers: [Self.weeklyRecapReminderID])
    }

    // MARK: - Les rappels laissés par l'ancien nom de l'app

    /// LE BILAN DU DIMANCHE ARRIVAIT EN DOUBLE (signalé le 27 décembre 2026, capture à l'appui :
    /// « Distance, séances, série — le récap » et « … série : le récap », à la même minute).
    ///
    /// Avant le 16 novembre, sous son ancien nom, l'app posait le bilan UNE FOIS, avec
    /// `repeats: true`, sous l'identifiant `prefixeDeLAncienNom + "weekly-recap-reminder"`. Le
    /// renommage a changé l'identifiant en `haizo.weekly-recap-reminder` : tout ce qui retire ou
    /// remplace le bilan vise depuis le nouveau nom, et l'ancienne demande, répétée, n'a plus
    /// jamais été touchée. Elle sonne donc chaque dimanche à côté de la nouvelle, avec le texte
    /// d'avant (le tiret cadratin trahit son âge), même pour qui a coupé les notifications du coach.
    ///
    /// Les deux autres rappels de l'époque (`daily-session-reminder`, `inactivity-reminder`)
    /// n'étaient pas répétés et ont expiré ; le préfixe les retire aussi s'il en restait. Aucun
    /// identifiant posé aujourd'hui ne commence par ce préfixe.
    static let prefixeDeLAncienNom = "runup."

    /// Ceux des identifiants en attente qui viennent de l'ancien nom. Pure, pour être éprouvée.
    static func rappelsDeLAncienNom(parmi identifiants: [String]) -> [String] {
        identifiants.filter { $0.hasPrefix(prefixeDeLAncienNom) }
    }

    /// Au lancement : retire les demandes en attente posées sous l'ancien nom. Sans effet quand il
    /// n'y en a pas, ce qui est le cas de toute installation faite après le 16 novembre.
    func retirerLesRappelsDeLAncienNom() {
        center.getPendingNotificationRequests { [center] demandes in
            let anciens = Self.rappelsDeLAncienNom(parmi: demandes.map(\.identifier))
            guard !anciens.isEmpty else { return }
            center.removePendingNotificationRequests(withIdentifiers: anciens)
        }
    }

    /// Fires a real system notification right away, for an in-the-moment event that already
    /// happened (daily goals bonus, etc.) — distinct from the scheduled reminders above, this has
    /// no trigger delay (`trigger: nil`) and isn't gated on `coachNotificationsEnabled`, matching
    /// `AppState.notify`'s own `coachOnly` reasoning: a gamification/celebration moment, not a
    /// coach nudge. Thanks to `willPresent` below, this shows as a real banner even while the app
    /// is already open in the foreground, not just when backgrounded. Still requires real,
    /// already-granted OS authorization like every other notification here — never prompts.
    /// Les notifications sont-elles autorisées ? Demandé AVANT d'aller chercher une prévision :
    /// inutile de réveiller la position et le réseau pour une notification qui ne partira pas.
    func isAuthorized() async -> Bool {
        await center.notificationSettings().authorizationStatus == .authorized
    }

    // MARK: - L'alerte météo de la séance (voir `AlerteMeteo`)

    /// Programme l'alerte d'un jour à l'heure dite : la veille à 19 h en général, « maintenant »
    /// pour un changement. L'identifiant est celui du jour (`MemoireDesAlertes.cle`) : une alerte
    /// reprogrammée REMPLACE la précédente, elle ne s'empile pas.
    func programmerLAlerteMeteo(_ alerte: AlerteMeteo.Alerte, le quand: Date, identifiant: String,
                                changement: Bool = false, calendrier: Calendar = .current) {
        let demain = !calendrier.isDate(quand, inSameDayAs: alerte.jour)
        let (titre, corps) = Self.texte(alerte, demain: demain)
        let content = UNMutableNotificationContent()
        content.title = changement ? String(localized: "La météo a changé") : titre
        content.body = changement ? titre + ". " + corps : corps
        content.sound = .default
        let delai = max(1, quand.timeIntervalSinceNow)
        let declencheur = UNTimeIntervalNotificationTrigger(timeInterval: delai, repeats: false)
        center.add(UNNotificationRequest(identifier: identifiant, content: content, trigger: declencheur))
    }

    /// « Finalement, le temps s'arrange » : l'alerte était partie, la prévision s'est remise au beau.
    func leverLAlerteMeteo(jour: Date, creneau: WeatherAdvice.Slot, identifiant: String,
                           calendrier: Calendar = .current) {
        let demain = !calendrier.isDateInToday(jour)
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Finalement, le temps s'arrange")
        content.body = String(localized: "Ton créneau \(Self.moment(creneau, demain: demain)) devrait être correct.")
        content.sound = .default
        center.add(UNNotificationRequest(identifier: identifiant, content: content,
                                         trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)))
    }

    func retirerLAlerteMeteo(identifiant: String) {
        center.removePendingNotificationRequests(withIdentifiers: [identifiant])
    }

    /// Toutes les alertes en attente, quand l'interrupteur s'éteint.
    func retirerLesAlertesMeteo() {
        center.getPendingNotificationRequests { [center] enAttente in
            center.removePendingNotificationRequests(
                withIdentifiers: enAttente.map(\.identifier).filter { $0.hasPrefix("meteo-") })
        }
        UserDefaults.standard.removeObject(forKey: MemoireDesAlertes.cleDesPreferences)
    }

    /// Le titre et le corps d'une alerte. Des phrases entières du catalogue, jamais assemblées :
    /// l'ordre des mots ne survit pas au passage en espagnol.
    static func texte(_ alerte: AlerteMeteo.Alerte, demain: Bool) -> (String, String) {
        let quand = moment(alerte.creneau, demain: demain)
        let valeur = alerte.valeur ?? 0
        switch alerte.nature {
        case .orage:
            return (String(localized: "Orage prévu \(quand)"),
                    String(localized: "Ta séance tombe sous l'orage. Décale-la, ou passe sur tapis."))
        case .neige:
            return (String(localized: "Neige ou verglas \(quand)"),
                    String(localized: "\(valeur) °C prévus. Prudence sur les trottoirs, et échauffe-toi au chaud."))
        case .pluie:
            if let plusSec = alerte.plusSec {
                return (String(localized: "Pluie prévue \(quand)"),
                        String(localized: "Ta séance passerait mieux \(moment(plusSec, demain: demain))."))
            }
            return (String(localized: "Pluie prévue \(quand)"),
                    String(localized: "Risque de pluie élevé sur ton créneau. Coupe-vent et casquette, ou tapis."))
        case .vent:
            return (String(localized: "Vent fort \(quand)"),
                    String(localized: "Jusqu'à \(valeur) km/h. Pars face au vent, tu rentreras dos au vent."))
        case .chaleur:
            return (String(localized: "Chaleur \(quand)"),
                    String(localized: "\(valeur) °C prévus. Bois avant de partir, et lève le pied sur l'allure."))
        case .froid:
            return (String(localized: "Grand froid \(quand)"),
                    String(localized: "\(valeur) °C prévus. Couvre les mains et la tête, et échauffe-toi à l'intérieur."))
        }
    }

    /// « ce matin » / « demain matin » — traduits, et jamais construits par concaténation :
    /// l'ordre des mots d'une phrase ne survit pas au passage en espagnol, et « demain » moins
    /// que tout le reste.
    private static func moment(_ slot: WeatherAdvice.Slot, demain: Bool) -> String {
        switch (slot, demain) {
        case (.morning, false): return String(localized: "ce matin")
        case (.noon, false): return String(localized: "ce midi")
        case (.evening, false): return String(localized: "ce soir")
        case (.morning, true): return String(localized: "demain matin")
        case (.noon, true): return String(localized: "demain midi")
        case (.evening, true): return String(localized: "demain soir")
        }
    }

    func postImmediateNotification(title: String, body: String) {
        center.getNotificationSettings { [center] settings in
            guard settings.authorizationStatus == .authorized else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(request)
        }
    }
}

extension NotificationService {
    /// Le genre d'une notification touchée, pour `notification_opened`. Une liste fermée : les
    /// notifications immédiates (la pluie) ont un identifiant aléatoire et tombent dans « autre ».
    static func genre(identifiant: String, distante: Bool) -> String {
        if distante { return "push" }
        if identifiant == weeklyRecapReminderID { return "weekly_recap" }
        if identifiant == inactivityReminderID { return "inactivity" }
        if identifiant.hasPrefix(RappelsDeSeance.prefixe) { return "session_reminder" }
        return "other"
    }
}

extension Notification.Name {
    /// Posted when she taps the weekly-recap notification — `RootTabView` listens and navigates,
    /// since this singleton has no reference to `AppState` to call `.go(.weeklyRecap)` directly.
    static let haizoOpenWeeklyRecap = Notification.Name("haizo.open-weekly-recap")
    /// Le rendez-vous du dimanche, touché depuis sa notification.
    static let haizoOuvrirLeRendezVous = Notification.Name("haizo.ouvrir-le-rendez-vous")
}

extension NotificationService: UNUserNotificationCenterDelegate {
    /// Without this, a notification that arrives while the app is already open (the common case
    /// for a push about a club-mate's kudos landing mid-session) is delivered silently — iOS only
    /// auto-banners ones received while the app is backgrounded.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    /// Fires when she taps a delivered notification (banner or from Notification Center) — only
    /// the weekly recap needs to route anywhere specific, everything else just opens the app to
    /// wherever it already was, as before.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifiant = response.notification.request.identifier
        if identifiant == Self.weeklyRecapReminderID {
            let rendezVous = response.notification.request.content.userInfo[Self.cleDuRendezVous] as? Bool == true
            NotificationCenter.default.post(name: rendezVous ? .haizoOuvrirLeRendezVous : .haizoOpenWeeklyRecap,
                                            object: nil)
        }
        // Une réponse du rituel du matin, donnée depuis le rappel : mise en attente, puis lue par
        // l'app dès qu'elle est là (voir `RituelDuMatin.prendreEnAttente`).
        if let forme = RituelDuMatin.forme(dAction: response.actionIdentifier) {
            RituelDuMatin.mettreEnAttente(forme)
            NotificationCenter.default.post(name: .haizoFormeDuMatin, object: nil)
        }
        // LA MESURE DU CHANTIER 7 : quelles notifications sont touchées. Le genre seulement, jamais
        // le texte ni la séance. Sans consentement, `Analytics` ne garde rien.
        let distante = response.notification.request.trigger is UNPushNotificationTrigger
        Analytics.shared.track(.notificationOuverte,
                               ["kind": .string(Self.genre(identifiant: identifiant, distante: distante))])
        completionHandler()
    }
}
