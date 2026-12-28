import Foundation

// MARK: - TON ANNÉE (28 décembre 2026)
//
// Le bilan d'une année civile, tiré des sorties du téléphone et rien d'autre. Strava publie le sien
// chaque décembre (« Year in Sport »), réservé à ses abonnés depuis 2026, avec des cartes à
// collectionner et des profils d'athlète. Celui-ci est gratuit, il se consulte toute l'année (« Ton
// année jusqu'ici »), et il parle aussi de ce que Strava ne voit pas : les records battus au milieu
// d'une sortie, la régularité semaine après semaine.
//
// # CE QUI COMPTE
//
// Toutes les disciplines pour le volume (sorties, kilomètres, temps, dénivelé, jours actifs) ; la
// course sur route seule pour les chronos (voir `MeilleursEfforts`). Il faut trois sorties dans
// l'année pour qu'il existe : en dessous, un « bilan » n'en est pas un — Strava pose la même règle.
//
// # LE PROFIL
//
// Une seule étiquette, la première règle qui s'applique, dans un ordre qui va du plus rare au plus
// courant. Chaque règle est un fait vérifiable sur les sorties, et la phrase qui l'accompagne le
// cite : pas d'horoscope. Les mots sont neutres (« Lève-tôt », « Métronome »), aucun accord à faire.

struct BilanDeLAnnee: Equatable {

    /// Ce que le bilan lit d'une sortie : de quoi le calculer sans SwiftData, donc le tester.
    struct Sortie: Equatable {
        var date: Date
        var discipline: Discipline
        var km: Double
        var secondes: Int
        var denivele: Int
        var efforts: EffortsDeLaSortie?
    }

    struct Part: Equatable {
        let discipline: Discipline
        let sorties: Int
        let km: Double
    }

    enum Moment: String, Equatable, CaseIterable {
        case matin, midi, apresMidi, soir, nuit

        /// Avant 10 h, de 10 h à 14 h, de 14 h à 18 h, de 18 h à 21 h, après 21 h (et avant 5 h).
        static func de(heure: Int) -> Moment {
            switch heure {
            case 5..<10: return .matin
            case 10..<14: return .midi
            case 14..<18: return .apresMidi
            case 18..<21: return .soir
            default: return .nuit
            }
        }

        var libelle: String {
            switch self {
            case .matin: return String(localized: "le matin")
            case .midi: return String(localized: "à midi")
            case .apresMidi: return String(localized: "l'après-midi")
            case .soir: return String(localized: "le soir")
            case .nuit: return String(localized: "la nuit")
            }
        }
    }

    enum Profil: String, Equatable, CaseIterable {
        case sommets, metronome, leveTot, noctambule, toucheATout, fond, chronos, pasAPas

        var titre: String {
            switch self {
            case .sommets: return String(localized: "L'appel des sommets")
            case .metronome: return String(localized: "Métronome")
            case .leveTot: return String(localized: "Lève-tôt")
            case .noctambule: return String(localized: "Noctambule")
            case .toucheATout: return String(localized: "Touche-à-tout")
            case .fond: return String(localized: "Le goût du fond")
            case .chronos: return String(localized: "Chasse aux chronos")
            case .pasAPas: return String(localized: "Pas à pas")
            }
        }
    }

    let annee: Int
    let sorties: Int
    let km: Double
    let secondes: Int
    let denivele: Int
    let joursActifs: Int
    /// Les disciplines pratiquées, la plus pratiquée (en sorties) d'abord.
    let parts: [Part]
    let plusLongueKm: Double
    let plusLongueDate: Date
    /// Le lundi de la semaine la plus chargée, et ses kilomètres.
    let semaineLaPlusForte: Date
    let kmDeLaSemaineLaPlusForte: Double
    /// 1 à 12.
    let moisLePlusFort: Int
    let kmDuMoisLePlusFort: Double
    /// Le plus grand nombre de semaines d'affilée avec au moins une sortie.
    let semainesDAffilee: Int
    let moment: Moment
    /// Les meilleurs efforts battus dans l'année : chaque fois qu'une sortie a fait mieux que tout
    /// ce qui précédait sur une distance.
    let recordsBattus: Int
    /// Le meilleur de l'année sur chaque distance courue.
    let meilleursDeLAnnee: [DistanceDEffort: MeilleursEfforts.Record]
    /// Les kilomètres de l'année d'avant, à la même date (le 31 décembre pour une année finie).
    /// Nil sans aucune sortie l'année d'avant.
    let kmAnneePrecedente: Double?
    let profil: Profil

    static let sortiesMinimum = 3

    /// L'année que l'écran présente : celle qui s'achève, et encore la précédente pendant les
    /// quinze premiers jours de janvier — personne ne veut un bilan de quatre jours le 4 janvier.
    static func anneePresentee(maintenant: Date, calendrier: Calendar = .current) -> Int {
        let c = calendrier.dateComponents([.year, .month, .day], from: maintenant)
        let annee = c.year ?? 2026
        return (c.month == 1 && (c.day ?? 1) <= 15) ? annee - 1 : annee
    }

    /// Le bilan de `annee`, jusqu'à `maintenant` pour l'année en cours. Nil sous trois sorties.
    static func calculer(_ toutes: [Sortie], annee: Int, maintenant: Date,
                         calendrier: Calendar = .current) -> BilanDeLAnnee? {
        let dAnnee = toutes.filter { calendrier.component(.year, from: $0.date) == annee && $0.date <= maintenant }
        guard dAnnee.count >= sortiesMinimum else { return nil }

        let km = dAnnee.reduce(0) { $0 + $1.km }
        let secondes = dAnnee.reduce(0) { $0 + $1.secondes }
        let denivele = dAnnee.reduce(0) { $0 + $1.denivele }
        let jours = Set(dAnnee.map { calendrier.startOfDay(for: $0.date) })

        let parts = Dictionary(grouping: dAnnee, by: \.discipline).map { discipline, liste in
            Part(discipline: discipline, sorties: liste.count, km: liste.reduce(0) { $0 + $1.km })
        }.sorted { ($0.sorties, $0.km) > ($1.sorties, $1.km) }

        // `max(by:)` rend le DERNIER des ex aequo ; on veut le premier dans le temps.
        let chronologiques = dAnnee.sorted { $0.date < $1.date }
        let plusLongue = chronologiques.reduce(chronologiques[0]) { $1.km > $0.km ? $1 : $0 }

        var lundi = calendrier
        lundi.firstWeekday = 2
        func debutDeSemaine(_ d: Date) -> Date {
            lundi.dateInterval(of: .weekOfYear, for: d)?.start ?? calendrier.startOfDay(for: d)
        }
        var parSemaine: [Date: Double] = [:]
        for s in dAnnee { parSemaine[debutDeSemaine(s.date), default: 0] += s.km }
        let semaine = parSemaine.min { ($0.value, $1.key) > ($1.value, $0.key) }
            ?? (key: debutDeSemaine(chronologiques[0].date), value: 0)

        var parMois: [Int: Double] = [:]
        for s in dAnnee { parMois[calendrier.component(.month, from: s.date), default: 0] += s.km }
        let mois = parMois.min { ($0.value, $1.key) > ($1.value, $0.key) } ?? (key: 1, value: 0)

        let semainesActives = Set(parSemaine.keys).sorted()
        var dAffilee = 0
        var courant = 0
        var precedente: Date?
        for s in semainesActives {
            if let p = precedente, let suivante = lundi.date(byAdding: .day, value: 7, to: p),
               lundi.isDate(suivante, inSameDayAs: s) {
                courant += 1
            } else {
                courant = 1
            }
            dAffilee = max(dAffilee, courant)
            precedente = s
        }

        var parMoment: [Moment: Int] = [:]
        for s in dAnnee { parMoment[Moment.de(heure: calendrier.component(.hour, from: s.date)), default: 0] += 1 }
        let moment = Moment.allCases.max { (parMoment[$0] ?? 0) < (parMoment[$1] ?? 0) } ?? .matin

        // Les chronos : la course sur route, comparée à TOUT ce qui précède, années passées comprises.
        let avecEfforts = toutes.filter { $0.discipline == .run && $0.date <= maintenant }
            .compactMap { s in s.efforts.map { (date: s.date, efforts: $0) } }
        let deLAnnee = avecEfforts.filter { calendrier.component(.year, from: $0.date) == annee }
        let recordsBattus = deLAnnee.reduce(0) { total, sortie in
            total + MeilleursEfforts.exploits(de: sortie, parmi: avecEfforts, calendrier: calendrier)
                .values.filter { $0 == .record }.count
        }
        let meilleurs = MeilleursEfforts.records(deLAnnee)

        let finDeLAnneePrecedente: Date = {
            // La même date un an plus tôt, pour comparer ce qui est comparable en cours d'année.
            calendrier.date(byAdding: .year, value: -1, to: maintenant) ?? maintenant
        }()
        let avant = toutes.filter {
            calendrier.component(.year, from: $0.date) == annee - 1 && $0.date <= finDeLAnneePrecedente
        }
        let kmAvant: Double? = avant.isEmpty ? nil : avant.reduce(0) { $0 + $1.km }

        let profil = Self.profil(sorties: dAnnee, km: km, denivele: denivele, semainesDAffilee: dAffilee,
                                 parts: parts, plusLongueKm: plusLongue.km, recordsBattus: recordsBattus,
                                 calendrier: calendrier)

        return BilanDeLAnnee(
            annee: annee, sorties: dAnnee.count, km: km, secondes: secondes, denivele: denivele,
            joursActifs: jours.count, parts: parts,
            plusLongueKm: plusLongue.km, plusLongueDate: plusLongue.date,
            semaineLaPlusForte: semaine.key, kmDeLaSemaineLaPlusForte: semaine.value,
            moisLePlusFort: mois.key, kmDuMoisLePlusFort: mois.value,
            semainesDAffilee: dAffilee, moment: moment,
            recordsBattus: recordsBattus, meilleursDeLAnnee: meilleurs,
            kmAnneePrecedente: kmAvant, profil: profil)
    }

    // MARK: Les seuils du profil

    static let deniveleParKmDesSommets: Double = 15
    static let kmMinimumDesSommets: Double = 100
    static let semainesDuMetronome = 20
    static let partDuLeveTot: Double = 0.5
    static let partDuNoctambule: Double = 0.4
    static let disciplinesDuToucheATout = 3
    static let sortiesParDisciplineDuToucheATout = 3
    static let kmDuFond: Double = 21
    static let recordsDesChronos = 3

    static func profil(sorties: [Sortie], km: Double, denivele: Int, semainesDAffilee: Int,
                       parts: [Part], plusLongueKm: Double, recordsBattus: Int,
                       calendrier: Calendar) -> Profil {
        let n = Double(max(1, sorties.count))
        let heures = sorties.map { calendrier.component(.hour, from: $0.date) }
        if km >= kmMinimumDesSommets, Double(denivele) / km >= deniveleParKmDesSommets { return .sommets }
        if semainesDAffilee >= semainesDuMetronome { return .metronome }
        if Double(heures.filter { (5..<9).contains($0) }.count) / n >= partDuLeveTot { return .leveTot }
        if Double(heures.filter { $0 >= 20 || $0 < 5 }.count) / n >= partDuNoctambule { return .noctambule }
        if parts.filter({ $0.sorties >= sortiesParDisciplineDuToucheATout }).count >= disciplinesDuToucheATout {
            return .toucheATout
        }
        if plusLongueKm >= kmDuFond { return .fond }
        if recordsBattus >= recordsDesChronos { return .chronos }
        return .pasAPas
    }

    /// La phrase qui justifie le profil, avec le fait qui le prouve.
    var phraseDuProfil: String {
        switch profil {
        case .sommets:
            return String(localized: "\(denivele) m de dénivelé positif cette année. Tu ne cherches pas le plat.")
        case .metronome:
            return String(localized: "\(semainesDAffilee) semaines d'affilée sans en sauter une. La régularité, c'est ce qui fait progresser.")
        case .leveTot:
            return String(localized: "La plupart de tes sorties partent avant 9 h. La journée commence par toi.")
        case .noctambule:
            return String(localized: "Une bonne part de tes sorties partent après 20 h. La ville est à toi.")
        case .toucheATout:
            return String(localized: "\(parts.count) disciplines pratiquées. Tu ne te laisses pas enfermer.")
        case .fond:
            let km = String(format: "%.1f", locale: .current, plusLongueKm)
            return String(localized: "Ta plus longue sortie : \(km) km. Les longues distances ne te font pas peur.")
        case .chronos:
            return String(localized: "\(recordsBattus) records battus cette année. Le chrono est ton terrain de jeu.")
        case .pasAPas:
            return String(localized: "\(sorties) sorties cette année, une après l'autre. C'est comme ça qu'on avance.")
        }
    }

    /// L'évolution face à l'année d'avant, en pourcentage de kilomètres. Nil sans année d'avant,
    /// ou quand elle n'avait aucun kilomètre.
    var evolutionEnPourcent: Int? {
        guard let avant = kmAnneePrecedente, avant > 0 else { return nil }
        return Int(((km - avant) / avant * 100).rounded())
    }
}

extension BilanDeLAnnee.Sortie {
    init(_ run: RunRecord) {
        self.init(date: run.date, discipline: run.discipline, km: run.distanceKm,
                  secondes: run.durationSeconds, denivele: run.elevationGainM, efforts: run.effortsConnus)
    }
}
