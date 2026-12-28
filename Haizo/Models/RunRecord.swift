import Foundation
import SwiftData

/// One completed run — a growing collection, queried newest-first. Mirrors `history` in app.jsx.
@Model
final class RunRecord {
    /// A GPS fix from the real route — plain lat/lng rather than `CLLocationCoordinate2D` (not
    /// natively `Codable`), so SwiftData can store it like any other value-type array (same
    /// pattern as `splits: [String]`). Feeds the share-card route trace; empty for runs with no
    /// GPS behind them (manually logged, or the no-GPS "Marquer comme faite" path).
    struct RoutePoint: Codable, Equatable {
        var lat: Double
        var lng: Double
        /// Real GPS altitude in meters, only when the fix's vertical accuracy was trustworthy
        /// (see `LocationService`) — Optional (not a 0 default) so it reads as "unknown" rather
        /// than "sea level" when there's no trustworthy reading, and so every run recorded
        /// before this field existed still decodes fine (a non-optional field with no inline
        /// default would fail Codable synthesis against old, key-less JSON).
        var altitude: Double?
        /// L'heure réelle du point GPS. Nil pour tout tracé enregistré avant le 20 décembre 2026,
        /// et pour les tracés qui ne viennent pas du GPS du téléphone : un fichier GPX ne porte
        /// alors pas d'heures, plutôt que des heures inventées (voir `GPXExporter`).
        var time: Date?

        init(lat: Double, lng: Double, altitude: Double? = nil, time: Date? = nil) {
            self.lat = lat
            self.lng = lng
            self.altitude = altitude
            self.time = time
        }

        /// Rien que des `decodeIfPresent` : ce point est ENREGISTRÉ, et le décodeur de SwiftData
        /// arrête le processus sur un `decode` dont la clé manque. La règle, et la panne qui l'a
        /// imposée, sont en tête de `Session.swift`.
        ///
        /// Zéro est un vrai point du globe, au large du Ghana — un repli qui ment. Mais un tracé
        /// est toujours lu en entier, pour une carte ou une vignette : rendre `nil` ici
        /// supposerait de pouvoir retirer un point d'un tableau depuis son propre décodeur, ce
        /// que Codable ne permet pas. Les consommateurs du tracé écartent déjà les points hors
        /// du cadre, et un point aberrant vaut mieux qu'un historique illisible.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            lat = try c.decodeIfPresent(Double.self, forKey: .lat) ?? 0
            lng = try c.decodeIfPresent(Double.self, forKey: .lng) ?? 0
            altitude = try c.decodeIfPresent(Double.self, forKey: .altitude)
            time = try c.decodeIfPresent(Date.self, forKey: .time)
        }

        private enum CodingKeys: String, CodingKey { case lat, lng, altitude, time }
    }

    var date: Date
    var title: String
    var distanceKm: Double
    var durationSeconds: Int
    var avgPace: String
    var avgHeartRate: Int
    var kcal: Int
    var elevationGainM: Int
    var splits: [String]
    /// Le type de séance que cette course a exécutée, indépendant de la langue.
    ///
    /// `title` est désormais le texte AFFICHÉ au moment de la course — donc traduit. C'est le bon
    /// choix pour l'historique (une course passée garde le libellé qu'elle a montré), mais ça
    /// casse tout ce qui LIT ce titre pour en déduire quelque chose : le badge « fractionné » du
    /// club comptait les courses dont le titre contient le mot « Fractionné », et ne se serait
    /// plus jamais débloqué en anglais ni en espagnol.
    ///
    /// C'est exactement l'erreur que le passage à `SessionKind` devait supprimer, reproduite un
    /// cran plus loin. Optionnel : les courses enregistrées avant ce champ valent nil, et le
    /// comptage retombe sur l'ancienne recherche de texte — qui reste juste pour elles, puisque
    /// leur titre, lui, est resté français.
    var sessionKind: SessionKind? = nil

    /// La photo que la personne a choisie pour cette sortie (deuxième passe, 14 décembre 2026).
    /// Elle remplace la carte en haut de la sortie, le tracé dessiné dessus. Gardée hors de la base
    /// (`externalStorage`) : quelques centaines de kilo-octets par sortie n'ont rien à faire dans
    /// les lignes qu'on parcourt pour l'historique. Elle ne quitte pas le téléphone.
    @Attribute(.externalStorage) var photo: Data? = nil

    /// Courir ou rouler, STOCKÉ EN TEXTE ET OPTIONNEL. Lire `discipline` juste en dessous.
    ///
    /// # CE QUI A PLANTÉ, ET POURQUOI C'ÉTAIT INÉVITABLE
    ///
    /// La première version écrivait `var discipline: Discipline = Discipline.run`, non
    /// optionnelle avec une valeur par défaut. Elle compilait, les tests passaient, et le build
    /// plantait au lancement chez toute personne ayant déjà des données.
    ///
    /// Le mécanisme est traître parce que le filet de sécurité ne se déclenche pas : la
    /// migration légère RÉUSSIT, elle ajoute bien la colonne. Mais elle l'ajoute à NULL sur
    /// toutes les lignes existantes — une valeur par défaut écrite en Swift ne remplit pas le
    /// magasin. Au premier accès, décoder NULL dans une propriété non optionnelle est fatal, et
    /// l'accueil lit les courses dès le lancement. `PersistenceController` ne voit rien : il
    /// n'attrape que l'échec d'OUVERTURE du magasin, qui n'a pas eu lieu.
    ///
    /// Les six autres propriétés ajoutées à ce fichier au fil du temps — `sessionKind`,
    /// `stravaActivityId`, `healthWorkoutID`, `shoeID`, `debriefedAt` — sont toutes optionnelles.
    /// Ce n'était pas un hasard de style.
    ///
    /// Le texte brut plutôt que l'énumération optionnelle : l'absence et la valeur illisible se
    /// traitent alors au même endroit, et aucun appelant n'a à manipuler un optionnel.
    var disciplineRaw: String? = nil

    /// La discipline, toujours définie. Une ligne sans valeur est une course — par construction,
    /// puisque l'app ne savait rien faire d'autre quand elle a été écrite (voir
    /// `Discipline.legacy`). Une valeur illisible retombe sur la même règle plutôt que de
    /// propager un optionnel dans cinquante appelants.
    ///
    /// Calculée, donc non persistée : c'est `disciplineRaw` qui va sur le disque.
    /// Le titre à AFFICHER, dans la langue courante.
    ///
    /// Même règle que `WorkoutSession.displayTitle`, et pour le même défaut : `title` est le
    /// libellé FRANÇAIS de l'archétype, écrit au moment de l'enregistrement. Il sortait tel quel
    /// sur l'écran de fin de course et dans la vidéo partagée — donc en français pour une
    /// utilisatrice anglaise ou espagnole. `sessionKind` porte l'identité indépendante de la
    /// langue ; le texte enregistré reste le repli des sorties antérieures à ce champ.
    var titreAffiche: String {
        guard let sessionKind else { return title }
        return String(localized: String.LocalizationValue(sessionKind.titleKey))
    }

    var discipline: Discipline {
        get { disciplineRaw.flatMap(Discipline.init(rawValue:)) ?? .legacy }
        set { disciplineRaw = newValue.rawValue }
    }
    var route: [RoutePoint] = []
    /// Non-nil only for a run imported from Strava (see `StravaService.importActivities`) — lets
    /// re-importing skip activities already pulled in, instead of duplicating History on every
    /// sync.
    var stravaActivityId: Int? = nil
    /// Non-nil seulement pour une course importée d'Apple Santé — l'identifiant de l'entraînement
    /// tel que Santé le porte.
    ///
    /// Même rôle que `stravaActivityId` juste au-dessus, et pour la même raison : l'import
    /// repasse sur la même fenêtre à chaque retour au premier plan, et sans clé stable il
    /// ajouterait la même sortie à l'historique autant de fois qu'on ouvre l'app. Cet
    /// identifiant-là est attribué par Santé et ne bouge plus.
    var healthWorkoutID: UUID? = nil
    /// Which `Shoe` this run was logged in, if any — a plain field (not a `@Relationship`) so
    /// deleting a `Shoe` never cascades onto real run history; `Shoe.totalKm` just stops counting
    /// a run whose shoe no longer exists.
    var shoeID: UUID? = nil
    /// Set once, the moment `DebriefSheet`'s VALIDER actually runs for this record — the real
    /// guard against crediting XP/streak/club-feed twice for the same run (a double-tap, or
    /// reopening the debrief for an already-validated run). `run.modelContext == nil` alone only
    /// ever protected the INSERT, not re-running the reward logic on an already-inserted record.
    var debriefedAt: Date? = nil
    /// L'identifiant sous lequel cette sortie a été publiée au club (`client_id` côté serveur),
    /// posé au moment du ressenti.
    ///
    /// Sans lui, rien ne reliait un relevé à sa publication : supprimer la sortie dans l'historique
    /// la laissait dans le fil du club, où les autres continuaient de la voir et de l'applaudir.
    /// Nil pour une sortie jamais publiée, ou publiée avant que ce champ n'existe : celles-là ne
    /// peuvent pas être retirées du fil depuis l'historique, seulement depuis le fil.
    var clubClientId: UUID? = nil

    /// Qui a encouragé pendant cette sortie, une personne par nom, dans l'ordre du premier
    /// encouragement (la course en direct, 19 décembre 2026). Vide pour toute sortie courue sans
    /// « Montrer quand je cours », et pour toutes celles d'avant. Des noms seulement : ni
    /// identifiant, ni heure. Ils restent sur le téléphone ; le serveur les a effacés à l'arrivée.
    var encouragements: [String] = []

    /// L'activité Strava où cette sortie est PARTIE (envoyée par Haizo, ou déjà là et complétée),
    /// 20 décembre 2026. À ne pas confondre avec `stravaActivityId`, qui dit qu'elle VIENT de Strava
    /// (importée) : l'historique s'en sert pour savoir que Haizo ne l'a pas écrite dans Santé, et une
    /// sortie envoyée l'a bien été. Nil tant qu'elle n'est pas sur Strava.
    var stravaEnvoyeeId: Int? = nil

    /// À quel point la sortie a suivi la séance prévue (27 décembre 2026), mesuré pendant la course
    /// GPS du téléphone. Nil pour tout ce qui ne se note pas et pour toutes les sorties d'avant :
    /// la règle, et la liste de ce qui n'a pas de note, sont en tête de `Realisation`.
    var realisation: Realisation? = nil

    /// Les étapes d'une course compromise ou d'une simulation HYROX suivie au chrono (28 décembre
    /// 2026) : chaque course, Roxzone et station, faite ou non, avec son temps et sa cible. Nil pour
    /// toute autre sortie. Voir `ChronoHyrox` et `BilanHyrox`.
    var etapesHyrox: [TempsDEtape]? = nil

    /// Les meilleurs efforts de la sortie (28 décembre 2026) : 1 km, 5 km, 10 km, semi, marathon,
    /// trouvés dans le tracé ou les temps au km. Nil tant qu'ils n'ont pas été calculés, et pour
    /// toute sortie qui n'est pas de la course sur route. Voir `MeilleursEfforts`.
    var efforts: EffortsDeLaSortie? = nil

    /// Les séries notées d'une séance de force (28 décembre 2026) : exercice, quantité, charge.
    /// Nil pour toute autre sortie, et pour une séance de force cochée sans rien noter. Voir
    /// `CarnetDeForce`.
    var series: [SerieFaite]? = nil

    init(
        date: Date = .now,
        title: String,
        distanceKm: Double,
        durationSeconds: Int,
        avgPace: String,
        avgHeartRate: Int,
        kcal: Int,
        elevationGainM: Int = 0,
        splits: [String] = [],
        route: [RoutePoint] = [],
        stravaActivityId: Int? = nil,
        healthWorkoutID: UUID? = nil,
        /// Posé par l'initialiseur plutôt qu'après coup : c'est lui qui décide aussi du titre
        /// quand la séance du jour était un repos. Voir `AdaptivePlanEngine.buildRunRecord`.
        sessionKind: SessionKind? = nil,
        discipline: Discipline = .run
    ) {
        self.date = date
        self.title = title
        self.distanceKm = distanceKm
        self.durationSeconds = durationSeconds
        self.avgPace = avgPace
        self.avgHeartRate = avgHeartRate
        self.kcal = kcal
        self.elevationGainM = elevationGainM
        self.splits = splits
        self.route = route
        self.stravaActivityId = stravaActivityId
        self.healthWorkoutID = healthWorkoutID
        self.sessionKind = sessionKind
        // Écrite explicitement : un relevé créé aujourd'hui sait de quoi il parle, et seules les
        // lignes antérieures au champ retombent sur `Discipline.legacy`.
        self.disciplineRaw = discipline.rawValue
    }
}

extension RunRecord {
    /// Est-ce que cette sortie bat quelque chose ? Les records que l'écran Stats affiche : la plus
    /// longue distance, la meilleure allure moyenne (plancher de 1 km, sinon un sprint de 300 m
    /// battrait tout).
    ///
    /// Depuis le 28 décembre 2026, aussi un meilleur effort battu : le 5 km le plus rapide jamais
    /// couru, même au milieu d'une sortie plus longue (voir `MeilleursEfforts`). Ces temps-là
    /// sont mesurés sur le tracé ou les temps au kilomètre, pas inventés. `history` exclut la
    /// sortie elle-même — se comparer à soi-même ferait de toute première course un record.
    static func beatsPersonalRecord(_ run: RunRecord, history: [RunRecord]) -> Bool {
        let others = history.filter { $0 !== run }
        // Une première sortie n'est un record de rien : il n'y a rien à battre.
        guard !others.isEmpty else { return false }

        if let efforts = run.effortsConnus,
           MeilleursEfforts.exploits(de: (date: run.date, efforts: efforts), parmi: others.avecEfforts)
            .values.contains(.record) {
            return true
        }

        if run.distanceKm > 0.05, others.allSatisfy({ run.distanceKm > $0.distanceKm }) { return true }

        guard run.distanceKm >= 1, let pace = PaceModel.parseSecPerKm(run.avgPace) else { return false }
        let previousBest = others.compactMap { other -> Double? in
            guard other.distanceKm >= 1 else { return nil }
            return PaceModel.parseSecPerKm(other.avgPace)
        }.min()
        guard let previousBest else { return false }
        return pace < previousBest
    }
}

extension RunRecord {
    /// Le rythme moyen, écrit comme la discipline l'écrit : « 5:18/km » à pied, « 25,3 km/h » à vélo,
    /// « 1:42/100 m » en bassin. `avgPace` est toujours stocké en minutes-secondes au kilomètre ; c'est
    /// ici qu'il devient ce qu'on lit. Écrire « /km » à la main sous une sortie à vélo affichait des
    /// kilomètres-heure comme des minutes au kilomètre. Une valeur illisible (« — ») est rendue telle
    /// quelle, sans unité : pas de mesure, pas d'unité.
    var rythmeEcrit: String {
        guard let secondesParKm = PaceModel.parseSecPerKm(avgPace) else { return avgPace }
        return TimeFormat.rythmeEcrit(discipline, secondesParKm: secondesParKm)
    }

    /// Le nom de cette mesure : « Allure » à pied et en bassin, « Vitesse » à vélo.
    var rythmeLibelle: String { discipline.rythmeLabel }
}

// MARK: - La même sortie, enregistrée deux fois

extension RunRecord {
    /// DEUX RELEVÉS POUR UNE SEULE SORTIE (chantier 8 du check-up, 5 décembre 2026).
    ///
    /// La montre et le téléphone lancés ensemble enregistrent chacun la sortie ; l'import d'Apple
    /// Santé peut aussi passer avant que la montre ait livré la sienne. L'historique montrait alors
    /// deux sorties, la semaine comptait double, et deux ressentis validés publiaient deux fois au
    /// club. Désormais le PREMIER relevé arrivé reste, et prend au second ce qui lui manque :
    /// le tracé et les temps au kilomètre du téléphone, le cœur et les calories de la montre, le
    /// type de séance. Rien n'est supprimé : le premier a pu être déjà validé, publié, compté.
    func completer(avec autre: RunRecord) {
        if route.isEmpty && !autre.route.isEmpty { route = autre.route }
        if splits.isEmpty && !autre.splits.isEmpty { splits = autre.splits }
        if avgHeartRate == 0 { avgHeartRate = autre.avgHeartRate }
        if kcal == 0 { kcal = autre.kcal }
        if elevationGainM == 0 { elevationGainM = autre.elevationGainM }
        if sessionKind == nil { sessionKind = autre.sessionKind }
        if healthWorkoutID == nil { healthWorkoutID = autre.healthWorkoutID }
        // Seule la course GPS du téléphone mesure la note : la montre ou Santé arrivés d'abord ne
        // l'ont pas, et la perdre ici la perdrait pour toujours.
        if realisation == nil { realisation = autre.realisation }
        if etapesHyrox == nil { etapesHyrox = autre.etapesHyrox }
        if series == nil { series = autre.series }
        // Les efforts dépendent du tracé et des temps au km qu'on vient peut-être de récupérer :
        // ils seront recalculés à la prochaine lecture.
        efforts = nil
    }

    /// La même sortie : à moins de cinq minutes (`HealthRunImport.sameRunWindow`), et dans la même
    /// discipline, la course et le trail comptant pour une (la montre ne dit pas laquelle).
    static func memeSortie(_ a: (date: Date, discipline: Discipline),
                           _ b: (date: Date, discipline: Discipline)) -> Bool {
        let memeDiscipline = a.discipline == b.discipline || (a.discipline.wearsShoes && b.discipline.wearsShoes)
        return memeDiscipline && abs(a.date.timeIntervalSince(b.date)) < HealthRunImport.sameRunWindow
    }
}
