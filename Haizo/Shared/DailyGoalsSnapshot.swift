import Foundation

/// One cell of the week strip, for the widget's compact day-by-day row — mirrors the handful of
/// `DayStatus` fields the widget actually renders (letter + done/today), rather than sharing the
/// app's own `DayStatus` type (which lives in `Haizo/Models/`, not `Shared/`, and carries a full
/// `Date` plus a 4-case state the widget doesn't need to distinguish at this size).
struct WidgetWeekDay: Codable, Equatable {
    var letter: String
    var isDone: Bool
    var isToday: Bool

    init(letter: String, isDone: Bool, isToday: Bool) {
        self.letter = letter
        self.isDone = isDone
        self.isToday = isToday
    }

    /// Décodage tolérant : l'instantané du widget est écrit par l'app et relu par une AUTRE
    /// PROCESSUS, qui n'est pas forcément de la même version — l'extension garde la sienne en
    /// mémoire jusqu'à ce que le système la relance. Une clé ajoutée d'un côté ne doit pas
    /// rendre l'instantané illisible de l'autre : le widget afficherait alors un écran vide
    /// jusqu'à la publication suivante. Voir `ci_scripts/check_decodage.py`.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        letter = try c.decodeIfPresent(String.self, forKey: .letter) ?? ""
        isDone = try c.decodeIfPresent(Bool.self, forKey: .isDone) ?? false
        isToday = try c.decodeIfPresent(Bool.self, forKey: .isToday) ?? false
    }

    private enum CodingKeys: String, CodingKey { case letter, isDone, isToday }

    /// Le rang du jour dans la bande, lundi = 0, à partir d'une date.
    ///
    /// # POURQUOI LE WIDGET NE CROIT PLUS `isToday`
    ///
    /// L'en-tête du widget écrit « Mardi » à partir de la date que le système lui donne. La
    /// pastille du jour lisait `isToday`, écrit par l'app au dernier instantané publié. Sur un
    /// vrai téléphone, le titre disait mardi pendant que la pastille cerclée était sur lundi :
    /// deux parties du même widget, deux jours différents, parce que l'une sait l'heure et
    /// l'autre récite ce qu'on lui a dit la veille.
    ///
    /// L'instantané ne garde donc que ce que lui seul sait — les jours bouclés — et le rang du
    /// jour se calcule.
    ///
    /// `Calendar.component(.weekday:)` rend 1 pour dimanche et 7 pour samedi. Ramener lundi à 0
    /// est un décalage de +5 modulo 7, et c'est exactement le genre de calcul qu'on croit juste :
    /// il est éprouvé sur les sept jours dans `HaizoTests`.
    static func rangDuJour(_ date: Date, calendrier: Calendar = Calendar(identifier: .gregorian)) -> Int {
        (calendrier.component(.weekday, from: date) + 5) % 7
    }
}

/// The tiny slice of `UserProfile` the Home Screen widget needs, mirrored into an App Group
/// container — the widget extension runs in its own process with no access to the main app's
/// SwiftData store, so it can only ever read what the app last chose to publish here. The app
/// writes a fresh snapshot (`AppState.publishWidgetSnapshot`) every time daily goals could have
/// changed, then asks WidgetKit to reload; the widget only ever reads via `load()`, never writes.
/// Deliberately just `progress`/`streak`/theme id — not the full `UserProfile` — so a change to
/// that model never has to think about what an entirely separate process/target does with it.
// Equatable so `AppState.publishWidgetSnapshot` can skip identical re-publishes — WidgetKit's
// daily reload budget is ~40-70; browsing the color nuancier alone used to burn through it and
// silently freeze the widget for the rest of the day.
struct DailyGoalsSnapshot: Codable, Equatable {
    /// [Séance du jour, Calories actives, Pas], each 0...1 — same order/meaning as
    /// `UserProfile.dailyGoalsProgress`.
    var progress: [Double]
    var streak: Int
    var accentThemeID: String
    var isLightMode: Bool
    /// `UserProfile.dailyGoalsDone`/`.dailyGoalsTotal` — the widget's own "X/3 bouclés" eyebrow,
    /// so it doesn't have to re-derive completion count from `progress` (which alone can't tell
    /// "1 done at 100%" apart from "all 3 half-done" without the same `>= 1` threshold logic
    /// `UserProfile` already applies once).
    var dailyGoalsDone: Int
    var dailyGoalsTotal: Int
    /// Raw remaining amounts (not just the 0...1 fractions in `progress`) so the widget can phrase
    /// a real sentence ("Encore 110 kcal actives et 2400 pas") instead of just showing the ring.
    var activeCaloriesRemaining: Int
    var stepsRemaining: Int
    /// Les objectifs eux-mêmes, et pas seulement ce qu'il en reste.
    ///
    /// Sans eux, le widget ne pouvait écrire que le reste, et il l'écrivait avec un signe moins :
    /// « -600 ». L'app, sur le même écran d'accueil, écrit « À FAIRE 0 /400 KCAL ». Deux façons
    /// de dire la même chose, dont une se lit comme un défaut. Avec l'objectif, le widget reprend
    /// la forme de l'app.
    ///
    /// Décodés avec une valeur par défaut, comme `isRestDay` : un instantané écrit par une
    /// version précédente ne doit pas faire échouer tout le décodage et renvoyer le widget à ses
    /// données d'exemple.
    var activeCaloriesGoal: Int = 0
    var stepsGoal: Int = 0
    /// Monday...Sunday, mirrors `UserProfile.weekStrip` — the medium widget's compact
    /// done/today/upcoming row underneath the ring.
    var weekStrip: [WidgetWeekDay]
    /// Rest day: the widget hides the séance goal bar and shows "Repos" instead of an empty
    /// "À faire" contradicting its own "X/2" denominator. Decoded with a default so a snapshot
    /// written by an older app build doesn't fail the whole decode (which would silently flip
    /// the widget to placeholder data).
    var isRestDay: Bool = false

    /// LA SÉANCE DU JOUR, telle que l'accueil de l'app l'écrit (`AccueilModele.hero`) : le grand
    /// nombre, son préfixe (« 5 × »), le titre et les mesures, déjà composés et traduits par l'app.
    ///
    /// Le widget était un tableau d'objectifs : un anneau et des libellés. L'accueil de l'app, lui,
    /// est une affiche, avec un grand chiffre et la séance du jour dessus. Le widget en est
    /// maintenant la miniature — d'où ces champs.
    ///
    /// TOUS OPTIONNELS, et décodés avec `decodeIfPresent` : un instantané écrit avant eux n'a pas
    /// de séance, et le widget retombe alors sur l'anneau seul plutôt que d'afficher un grand
    /// chiffre inventé. `nil` veut dire « on ne sait pas », jamais « repos » (le repos est
    /// `heroNombre == "Off"`, écrit par l'app).
    var heroPrefixe: String? = nil
    var heroNombre: String? = nil
    var heroTitre: String? = nil
    /// « 39 min · 6:18/km · Z2 », composé par l'app comme la pilule de l'accueil.
    var heroMesures: String? = nil
    /// La séance du jour est déjà faite.
    var heroFaite: Bool = false

    /// LE JOUR DÉCRIT, ET LA SÉANCE DU LENDEMAIN (chantier 8 du check-up). Voir `JourPublie` et
    /// `pour(_:)`. `nil` pour un instantané écrit avant ces champs : il s'affiche alors comme
    /// avant. `demainConnu` est faux quand le lendemain n'est pas encore planifié (le dimanche,
    /// la semaine suivante n'existe pas encore) : le widget montre alors l'anneau seul.
    var jour: Date? = nil
    var demainConnu: Bool = false
    var demainRepos: Bool = false
    var demainPrefixe: String? = nil
    var demainNombre: String? = nil
    var demainTitre: String? = nil
    var demainMesures: String? = nil
    /// Demain porte une séance clé (fractionné, seuil, sortie longue) : la seule où la question du
    /// matin se pose. Voir `RituelDuMatin.vautLaPeine`.
    var demainCle: Bool = false

    /// LA QUESTION DU MATIN se pose aussi sur le widget (chantier « la signature ») : trois boutons,
    /// « Pleine forme », « Ça va », « Coup de mou », qui ouvrent l'app sur la séance adaptée. Vrai
    /// quand l'app la pose elle-même (`RituelDuMatin.doitDemander`). Le lendemain, avant que l'app
    /// ne republie, `pour(_:)` la pose sur la séance de demain : personne n'y a encore répondu.
    var questionDuMatin: Bool = false

    private enum CodingKeys: String, CodingKey {
        case progress, streak, accentThemeID, isLightMode, dailyGoalsDone, dailyGoalsTotal
        case activeCaloriesRemaining, stepsRemaining, weekStrip, isRestDay
        case activeCaloriesGoal, stepsGoal
        case heroPrefixe, heroNombre, heroTitre, heroMesures, heroFaite
        case jour, demainConnu, demainRepos, demainPrefixe, demainNombre, demainTitre, demainMesures
        case questionDuMatin, demainCle
    }

    init(progress: [Double], streak: Int, accentThemeID: String, isLightMode: Bool,
         dailyGoalsDone: Int, dailyGoalsTotal: Int, activeCaloriesRemaining: Int,
         stepsRemaining: Int, weekStrip: [WidgetWeekDay], isRestDay: Bool = false,
         activeCaloriesGoal: Int = 0, stepsGoal: Int = 0,
         heroPrefixe: String? = nil, heroNombre: String? = nil, heroTitre: String? = nil,
         heroMesures: String? = nil, heroFaite: Bool = false) {
        self.progress = progress
        self.streak = streak
        self.accentThemeID = accentThemeID
        self.isLightMode = isLightMode
        self.dailyGoalsDone = dailyGoalsDone
        self.dailyGoalsTotal = dailyGoalsTotal
        self.activeCaloriesRemaining = activeCaloriesRemaining
        self.stepsRemaining = stepsRemaining
        self.weekStrip = weekStrip
        self.isRestDay = isRestDay
        self.activeCaloriesGoal = activeCaloriesGoal
        self.stepsGoal = stepsGoal
        self.heroPrefixe = heroPrefixe
        self.heroNombre = heroNombre
        self.heroTitre = heroTitre
        self.heroMesures = heroMesures
        self.heroFaite = heroFaite
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        progress = try c.decodeIfPresent([Double].self, forKey: .progress) ?? []
        streak = try c.decodeIfPresent(Int.self, forKey: .streak) ?? 0
        // "rose" est la valeur de ThemeStore.accentParDefaut, recopiee ici : ce fichier est
        // compile dans la cible HaizoWidgets, qui ne voit pas Haizo/DesignSystem.
        accentThemeID = try c.decodeIfPresent(String.self, forKey: .accentThemeID) ?? "rose"
        // `false` ET NON `true`, CONTRAIREMENT AU DÉFAUT DE L'APP, et c'est voulu : un instantané
        // sans cette clé a été écrit par une version de l'app ANTÉRIEURE à la clé, donc par
        // quelqu'un qui a déjà un profil — et un profil déjà enregistré reste en sombre. Mettre
        // `true` ici afficherait un widget clair à côté d'une app sombre, le temps du prochain
        // lancement.
        isLightMode = try c.decodeIfPresent(Bool.self, forKey: .isLightMode) ?? false
        dailyGoalsDone = try c.decodeIfPresent(Int.self, forKey: .dailyGoalsDone) ?? 0
        dailyGoalsTotal = try c.decodeIfPresent(Int.self, forKey: .dailyGoalsTotal) ?? 3
        activeCaloriesRemaining = try c.decodeIfPresent(Int.self, forKey: .activeCaloriesRemaining) ?? 0
        stepsRemaining = try c.decodeIfPresent(Int.self, forKey: .stepsRemaining) ?? 0
        weekStrip = try c.decodeIfPresent([WidgetWeekDay].self, forKey: .weekStrip) ?? []
        isRestDay = try c.decodeIfPresent(Bool.self, forKey: .isRestDay) ?? false
        activeCaloriesGoal = try c.decodeIfPresent(Int.self, forKey: .activeCaloriesGoal) ?? 0
        stepsGoal = try c.decodeIfPresent(Int.self, forKey: .stepsGoal) ?? 0
        heroPrefixe = try c.decodeIfPresent(String.self, forKey: .heroPrefixe)
        heroNombre = try c.decodeIfPresent(String.self, forKey: .heroNombre)
        heroTitre = try c.decodeIfPresent(String.self, forKey: .heroTitre)
        heroMesures = try c.decodeIfPresent(String.self, forKey: .heroMesures)
        heroFaite = try c.decodeIfPresent(Bool.self, forKey: .heroFaite) ?? false
        jour = try c.decodeIfPresent(Date.self, forKey: .jour)
        demainConnu = try c.decodeIfPresent(Bool.self, forKey: .demainConnu) ?? false
        demainRepos = try c.decodeIfPresent(Bool.self, forKey: .demainRepos) ?? false
        demainPrefixe = try c.decodeIfPresent(String.self, forKey: .demainPrefixe)
        demainNombre = try c.decodeIfPresent(String.self, forKey: .demainNombre)
        demainTitre = try c.decodeIfPresent(String.self, forKey: .demainTitre)
        demainMesures = try c.decodeIfPresent(String.self, forKey: .demainMesures)
        questionDuMatin = try c.decodeIfPresent(Bool.self, forKey: .questionDuMatin) ?? false
        demainCle = try c.decodeIfPresent(Bool.self, forKey: .demainCle) ?? false
    }

    /// CE QUE LE WIDGET MONTRE À `date`, et pas seulement ce qui a été publié.
    ///
    /// Le jour publié : tel quel. Le lendemain : la séance de demain, pas encore faite, et des
    /// objectifs du jour remis à zéro (les pas et les calories d'hier ne sont pas ceux
    /// d'aujourd'hui). Le lundi, la bande de la semaine repart vide. Plus tard : plus de séance
    /// affichée, l'anneau seul et à zéro, jusqu'à ce que l'app republie.
    func pour(_ date: Date, calendrier: Calendar = .current) -> DailyGoalsSnapshot {
        guard let jour else { return self }
        let ecart = JourPublie.ecart(publieLe: jour, maintenant: date, calendrier: calendrier)
        if ecart == 0 { return self }
        var suite = self
        suite.jour = calendrier.startOfDay(for: date)
        suite.progress = progress.map { _ in 0 }
        suite.dailyGoalsDone = 0
        suite.activeCaloriesRemaining = activeCaloriesGoal
        suite.stepsRemaining = stepsGoal
        suite.heroFaite = false
        suite.demainConnu = false
        let lendemainConnu = ecart == 1 && demainConnu
        suite.heroPrefixe = lendemainConnu ? demainPrefixe : nil
        suite.heroNombre = lendemainConnu ? demainNombre : nil
        suite.heroTitre = lendemainConnu ? demainTitre : nil
        suite.heroMesures = lendemainConnu ? demainMesures : nil
        suite.isRestDay = lendemainConnu && demainRepos
        // Un nouveau jour avec une séance clé : la question n'a pas encore de réponse.
        suite.questionDuMatin = lendemainConnu && !demainRepos && demainCle
        suite.demainCle = false
        suite.dailyGoalsTotal = suite.isRestDay ? 2 : 3
        // Une nouvelle semaine commence (le jour publié était un dimanche), ou on ne sait plus
        // où on en est : rien n'y est encore fait.
        let changeDeSemaine = calendrier.component(.weekday, from: jour) == 1
        if ecart == nil || changeDeSemaine {
            suite.weekStrip = weekStrip.map { WidgetWeekDay(letter: $0.letter, isDone: false, isToday: false) }
        }
        return suite
    }

    /// L'état vide honnête — ce que le widget montre avant que l'app ait jamais publié
    /// (installation neuve), plutôt que des chiffres de démonstration inventés.
    ///
    /// `isLightMode: true` : une installation neuve, c'est exactement le cas où l'app ouvre en
    /// clair. Le widget doit dire la même chose qu'elle.
    static var empty: DailyGoalsSnapshot {
        DailyGoalsSnapshot(progress: [0, 0, 0], streak: 0, accentThemeID: "rose", isLightMode: true,
                           dailyGoalsDone: 0, dailyGoalsTotal: 3, activeCaloriesRemaining: 0,
                           stepsRemaining: 0, weekStrip: [])
    }

    static let appGroupID = "group.com.hicsuntco.runup"
    private static let defaultsKey = "haizo.widget.daily-goals-snapshot"
    // `UserDefaults(suiteName:)` re-resolves the App Group container each time it's instantiated —
    // not free — and this is written on every launch/foreground/goal change and read on every
    // widget timeline reload, so a fresh instance (and fresh encoder/decoder) per call adds up.
    private static let defaults = UserDefaults(suiteName: appGroupID)
    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

    static func save(_ snapshot: DailyGoalsSnapshot) {
        guard let defaults, let data = try? encoder.encode(snapshot) else { return }
        defaults.set(data, forKey: defaultsKey)
    }

    static func load() -> DailyGoalsSnapshot? {
        guard let defaults, let data = defaults.data(forKey: defaultsKey) else { return nil }
        return try? decoder.decode(DailyGoalsSnapshot.self, from: data)
    }
}
