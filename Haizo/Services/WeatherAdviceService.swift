import Foundation
import SwiftData
import CoreLocation

/// Une passe de conseil météo : décider, annoncer, retenir.
///
/// # POURQUOI CE SERVICE EXISTE SÉPARÉMENT D'`AppState`
///
/// Parce qu'il a maintenant DEUX appelants, et qu'un seul des deux a un `AppState`.
///
/// Le premier est l'ouverture de l'app, par le rafraîchissement quotidien. Le second est
/// `WeatherBackgroundRefresh`, qu'iOS réveille sans interface : `AppState` est construit dans
/// l'`onAppear` de `RootView`, qui ne se produit pas quand l'app est lancée en arrière-plan. La
/// logique ne pouvait donc pas rester une méthode privée d'`AppState` — elle aurait été
/// inatteignable depuis le seul chemin qui fait arriver la notification sans qu'on ouvre l'app.
///
/// Il ne DÉCIDE rien lui-même : `WeatherAdvice` décide, et c'est une fonction pure et testée. Ici
/// il n'y a que le va-et-vient — lire le profil, aller chercher la prévision, écrire ce qu'on a
/// retenu.
@MainActor
struct WeatherAdviceService {

    /// D'où vient la passe. Ne sert qu'à la mesure, et cette mesure est le SEUL moyen de savoir si
    /// le réveil en arrière-plan se produit vraiment : iOS décide seul quand l'accorder, rien ne
    /// le signale, et sans ce champ on ne pourrait que supposer.
    enum Source: String {
        case app
        case arrierePlan = "background"
    }

    let modelContext: ModelContext
    let weather: RunWeatherService

    /// Aujourd'hui, demain et après-demain : l'alerte part la veille, il faut donc voir au moins
    /// le lendemain ; le surlendemain permet de la programmer dès aujourd'hui si l'app n'est pas
    /// rouverte demain.
    static let joursSurveilles = 3

    /// Une passe complète : lire la prévision, décider l'alerte de chaque jour de séance, la
    /// programmer, la changer ou la lever. Voir `AlerteMeteo`.
    ///
    /// `demanderLaPosition` est faux en arrière-plan, et ce n'est pas une optimisation. Avec une
    /// autorisation « pendant l'utilisation », une demande de position ponctuelle depuis un
    /// processus réveillé sans interface n'a aucune raison d'aboutir — l'app n'est pas « en cours
    /// d'utilisation ». Le repli, lui, est déjà sur le téléphone : le départ de la dernière
    /// course. On court presque toujours du même endroit.
    func alerter(profile: UserProfile, source: Source, demanderLaPosition: Bool = true) async {
        guard profile.weatherAlertsEnabled else {
            // Éteinte dans les réglages : ce qui était programmé ne part plus.
            NotificationService.shared.retirerLesAlertesMeteo()
            return
        }
        guard await NotificationService.shared.isAuthorized() else { return }

        let calendrier = Calendar.current
        let maintenant = Date.now
        let creneau = WeatherAdvice.Slot.from(profile.preferredTimeOfDay)
        let aujourdhui = calendrier.startOfDay(for: maintenant)
        let heures = await weather.hours(pour: aujourdhui, jours: Self.joursSurveilles,
                                         fallback: departDeLaDerniereCourse(),
                                         demanderLaPosition: demanderLaPosition)
        // Pas de prévision n'est pas du beau temps : on ne touche à rien de ce qui est programmé.
        guard !heures.isEmpty else { return }

        var memoire = MemoireDesAlertes.lire()
        for decalage in 0..<Self.joursSurveilles {
            guard let jour = calendrier.date(byAdding: .day, value: decalage, to: aujourdhui) else { continue }
            let cle = MemoireDesAlertes.cle(jour, calendrier: calendrier)
            // Un jour sans séance n'a rien à craindre du temps.
            let alerte = Self.courtElle(le: jour, profile, maintenant: maintenant, calendrier: calendrier)
                ? AlerteMeteo.alerte(pour: jour, hours: heures, creneau: creneau, calendrier: calendrier)
                : nil
            switch AlerteMeteo.geste(alerte: alerte, jour: jour, creneau: creneau, entree: memoire[cle],
                                     maintenant: maintenant, calendrier: calendrier) {
            case .programmer(let alerte, let quand):
                NotificationService.shared.programmerLAlerteMeteo(alerte, le: quand, identifiant: cle)
                memoire[cle] = AlerteMeteo.Entree(nature: alerte.nature, depart: quand)
                Self.mesurer(source, geste: "scheduled", nature: alerte.nature.rawValue)
            case .changer(let alerte):
                NotificationService.shared.programmerLAlerteMeteo(alerte, le: maintenant, identifiant: cle,
                                                                 changement: true)
                memoire[cle] = AlerteMeteo.Entree(nature: alerte.nature, depart: maintenant)
                Self.mesurer(source, geste: "changed", nature: alerte.nature.rawValue)
            case .lever:
                NotificationService.shared.leverLAlerteMeteo(jour: jour, creneau: creneau, identifiant: cle)
                memoire[cle] = AlerteMeteo.Entree(nature: nil, depart: maintenant)
                Self.mesurer(source, geste: "lifted", nature: "none")
            case .retirer:
                NotificationService.shared.retirerLAlerteMeteo(identifiant: cle)
                memoire[cle] = nil
            case .rien:
                break
            }
        }
        memoire.oublierAvant(aujourdhui)
        memoire.ecrire()
    }

    /// `weather_advice_sent`, le même événement qu'avant : `source` dit toujours si le réveil en
    /// arrière-plan fonctionne. `nature` porte maintenant la nature de l'alerte, `geste` ce qui en
    /// a été fait.
    private static func mesurer(_ source: Source, geste: String, nature: String) {
        Analytics.shared.track(.weatherAdviceSent, [
            "source": .string(source.rawValue),
            "nature": .string(nature),
            "geste": .string(geste)
        ])
    }

    /// Le départ de la dernière course, qui sert de repli de position.
    private func departDeLaDerniereCourse() -> CLLocationCoordinate2D? {
        let borne = Calendar.current.date(byAdding: .month, value: -3, to: .now) ?? .distantPast
        var descripteur = FetchDescriptor<RunRecord>(
            predicate: #Predicate { $0.date > borne },
            sortBy: [SortDescriptor(\RunRecord.date, order: .reverse)])
        descripteur.fetchLimit = 10
        let recentes = (try? modelContext.fetch(descripteur)) ?? []
        return recentes.compactMap { $0.route.first }.first
            .map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
    }

    /// Est-ce qu'elle court ce jour-là ?
    ///
    /// Trois réponses, parce que la question n'a pas la même source selon le jour :
    ///
    /// - **Aujourd'hui** : `todaySession`, la séance réellement posée, décalages compris.
    /// - **Un autre jour de CETTE semaine** : `weekSessions`, le plan généré de la semaine.
    /// - **Un jour de la semaine SUIVANTE** : `runningDays`, l'intention déclarée. Et c'est le cas
    ///   qui compte le plus ici — un dimanche soir, le jour visé est un lundi qui n'est pas encore
    ///   généré. Le chercher dans `weekSessions` rendrait le lundi PASSÉ, c'est-à-dire la séance
    ///   d'il y a six jours, et un dimanche soir sur deux donnerait la mauvaise réponse.
    static func courtElle(le jour: Date, _ profile: UserProfile,
                          maintenant: Date = .now, calendrier: Calendar = .current) -> Bool {
        if calendrier.isDate(jour, inSameDayAs: maintenant) {
            return profile.todaySession.durationMinutes > 0
        }
        let index = AdaptivePlanEngine.weekdayIndex(for: jour, calendrier: calendrier)
        guard Self.memeSemaineDePlan(jour, maintenant, calendrier) else {
            return profile.runningDays.contains(index)
        }
        let prevue = profile.weekSessions.first { $0.weekday == index }?.session
        return (prevue?.durationMinutes ?? 0) > 0
    }

    /// Deux dates tombent-elles dans la même semaine DE PLAN ?
    ///
    /// # POURQUOI PAS `isDate(_:equalTo:toGranularity: .weekOfYear)`
    ///
    /// Parce que cette granularité suit `Calendar.firstWeekday`, qui dépend de la LANGUE de
    /// l'appareil. En France la semaine commence le lundi et la réponse tombait juste ; aux
    /// États-Unis elle commence le dimanche, donc un dimanche et le lundi suivant sont déclarés
    /// dans la même semaine. Le conseil du dimanche soir allait alors chercher le lundi dans le
    /// plan de la semaine en cours — c'est-à-dire le lundi PASSÉ, la séance d'il y a six jours —
    /// exactement le défaut que ce code existe pour éviter, et seulement pour une partie des
    /// gens. C'est la pire forme : juste chez soi, faux ailleurs.
    ///
    /// La semaine du plan, elle, va TOUJOURS du lundi au dimanche : `weekSessions` est indexé par
    /// `weekdayIndex`, qui vaut 0 le lundi quelle que soit la langue. On compare donc des lundis,
    /// calculés par cette même fonction — la question « quelle semaine » reçoit ainsi la même
    /// réponse que la question « quel jour », ce qui est la seule façon qu'elles ne se
    /// contredisent pas.
    static func memeSemaineDePlan(_ une: Date, _ autre: Date, _ calendrier: Calendar) -> Bool {
        guard let lundiDUne = lundiDeLaSemaine(une, calendrier),
              let lundiDeLAutre = lundiDeLaSemaine(autre, calendrier) else { return false }
        return lundiDUne == lundiDeLAutre
    }

    private static func lundiDeLaSemaine(_ jour: Date, _ calendrier: Calendar) -> Date? {
        let index = AdaptivePlanEngine.weekdayIndex(for: jour, calendrier: calendrier)
        return calendrier.date(byAdding: .day, value: -index, to: calendrier.startOfDay(for: jour))
    }
}

/// CE QUI A ÉTÉ PROGRAMMÉ OU ENVOYÉ, JOUR PAR JOUR, pour ne jamais répéter une alerte.
///
/// Dans les préférences de l'appareil et non dans `UserProfile` : c'est l'état des notifications
/// de CE téléphone, qui ne se restaure pas sur un autre et n'a rien à faire dans la sauvegarde.
/// Trois jours au plus, effacés au fil de l'eau.
struct MemoireDesAlertes {
    static let cleDesPreferences = "alertesMeteo.memoire"
    private var parJour: [String: AlerteMeteo.Entree]

    subscript(cle: String) -> AlerteMeteo.Entree? {
        get { parJour[cle] }
        set { parJour[cle] = newValue }
    }

    /// « meteo-2026-12-20 » : la clé de la mémoire ET l'identifiant de la notification.
    static func cle(_ jour: Date, calendrier: Calendar = .current) -> String {
        let c = calendrier.dateComponents([.year, .month, .day], from: jour)
        return String(format: "meteo-%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func lire(_ preferences: UserDefaults = .standard) -> MemoireDesAlertes {
        guard let donnees = preferences.data(forKey: cleDesPreferences),
              let parJour = try? JSONDecoder().decode([String: AlerteMeteo.Entree].self, from: donnees)
        else { return MemoireDesAlertes(parJour: [:]) }
        return MemoireDesAlertes(parJour: parJour)
    }

    func ecrire(_ preferences: UserDefaults = .standard) {
        guard let donnees = try? JSONEncoder().encode(parJour) else { return }
        preferences.set(donnees, forKey: Self.cleDesPreferences)
    }

    mutating func oublierAvant(_ jour: Date, calendrier: Calendar = .current) {
        let seuil = Self.cle(jour, calendrier: calendrier)
        // Les clés sont des dates écrites année-mois-jour : l'ordre alphabétique est l'ordre du temps.
        parJour = parJour.filter { $0.key >= seuil }
    }
}
