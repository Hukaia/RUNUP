import Foundation

/// LES SÉANCES FAITES (chantiers Ladder, 20 décembre 2026).
///
/// Ce qui se récompense ici, c'est d'avoir suivi son programme, pas d'avoir couru loin : une
/// semaine TENUE est une semaine où toutes les séances prévues ont été faites. Les jours de repos
/// en font partie par construction : ils sont dans le plan, ils ne cassent rien.
///
/// Trois choses en découlent, toutes calculées sur le téléphone :
///   · la série des semaines tenues d'affilée ;
///   · une médaille à la fin de chaque bloc du programme (base, spécifique, affûtage ; un cycle de
///     quatre semaines pour un programme sans date de course), avec ses vrais chiffres ;
///   · des paliers de séances faites du plan (10, 25, 50…).
///
/// # D'où viennent les semaines passées
///
/// Le programme ne garde que la semaine en cours. Le bilan de chaque semaine est donc ENREGISTRÉ
/// au moment où elle se termine, là où le moteur passe à la suivante
/// (`AdaptivePlanEngine.refreshProgramForCurrentDate`), avec les chiffres mêmes qui décident du
/// palier de la semaine d'après (`bilanDeLaSemaine`). Les semaines courues avant cette version
/// n'ont pas de bilan : la série et les médailles commencent avec elle, et le disent.
struct BilanDeSemaine: Codable, Equatable {
    /// Le lundi de la semaine, à minuit, dans le calendrier lundi-premier du moteur.
    var lundi: Date
    /// Son numéro dans le programme (1, 2…).
    var numero: Int
    /// `AdaptivePlanEngine.TrainingBlock.rawValue`, identifiant stable.
    var bloc: String
    var prevues: Int
    var faites: Int
    /// Le départ du programme : deux programmes successifs ne partagent pas leurs médailles.
    var debutDuProgramme: Date
    /// La longueur du programme, nil pour un programme sans date de course.
    var totalSemaines: Int?

    var tenue: Bool { prevues > 0 && faites >= prevues }

    init(lundi: Date, numero: Int, bloc: String, prevues: Int, faites: Int,
         debutDuProgramme: Date, totalSemaines: Int?) {
        self.lundi = lundi
        self.numero = numero
        self.bloc = bloc
        self.prevues = prevues
        self.faites = faites
        self.debutDuProgramme = debutDuProgramme
        self.totalSemaines = totalSemaines
    }

    /// Rien que des `decodeIfPresent` : ce bilan est ENREGISTRÉ dans le profil, et le décodeur de
    /// SwiftData arrête le processus sur un `decode` dont la clé manque (voir `check_decodage.py`).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lundi = try c.decodeIfPresent(Date.self, forKey: .lundi) ?? .distantPast
        numero = try c.decodeIfPresent(Int.self, forKey: .numero) ?? 0
        bloc = try c.decodeIfPresent(String.self, forKey: .bloc) ?? ""
        prevues = try c.decodeIfPresent(Int.self, forKey: .prevues) ?? 0
        faites = try c.decodeIfPresent(Int.self, forKey: .faites) ?? 0
        debutDuProgramme = try c.decodeIfPresent(Date.self, forKey: .debutDuProgramme) ?? .distantPast
        totalSemaines = try c.decodeIfPresent(Int.self, forKey: .totalSemaines)
    }

    private enum CodingKeys: String, CodingKey {
        case lundi, numero, bloc, prevues, faites, debutDuProgramme, totalSemaines
    }
}

/// Une médaille de bloc : un bloc du programme mené à son terme, et ce qui y a été fait.
struct MedailleDeBloc: Equatable, Identifiable {
    enum Genre: Equatable {
        case base, specifique, affutage
        /// Un cycle de quatre semaines d'un programme sans date de course, numéroté depuis 1.
        case cycle(Int)
    }
    var genre: Genre
    var premierLundi: Date
    var semaines: Int
    var prevues: Int
    var faites: Int
    var tenues: Int

    var id: Date { premierLundi }
    /// Toutes les séances du bloc faites : la médaille pleine.
    var pleine: Bool { prevues > 0 && faites >= prevues }

    var titre: String {
        switch genre {
        case .base: return String(localized: "Bloc de base")
        case .specifique: return String(localized: "Bloc spécifique")
        case .affutage: return String(localized: "Affûtage")
        case .cycle(let n): return String(localized: "Cycle \(n)")
        }
    }
}

enum SeancesFaites {
    /// Assez pour plusieurs années de programmes ; au-delà, les plus anciens s'effacent.
    static let bilansGardes = 260
    /// Un cycle d'un programme sans date : quatre semaines, la quatrième allégée.
    static let semainesParCycle = 4
    static let paliers = [10, 25, 50, 100, 200, 365, 500]
    /// À partir de deux semaines tenues d'affilée, la notification dit la série : « 1 semaine
    /// tenue d'affilée » ne dirait rien de plus que « semaine tenue ».
    static let serieAnnoncee = 2

    /// Ajoute (ou remplace, à lundi égal) le bilan d'une semaine. Rejouer une transition ne
    /// compte donc jamais une semaine deux fois.
    static func enregistrer(_ bilan: BilanDeSemaine, dans liste: [BilanDeSemaine]) -> [BilanDeSemaine] {
        var nouvelle = liste.filter { !memeJour($0.lundi, bilan.lundi) }
        nouvelle.append(bilan)
        nouvelle.sort { $0.lundi < $1.lundi }
        return Array(nouvelle.suffix(bilansGardes))
    }

    /// LES SEMAINES TENUES D'AFFILÉE, jusqu'à aujourd'hui.
    ///
    /// La semaine en cours compte dès qu'elle est tenue (toutes ses séances faites avant le
    /// dimanche) ; tant qu'elle ne l'est pas, elle ne casse rien, la série reprend à la semaine
    /// d'avant. Une semaine manquante dans la liste (programme interrompu, app fermée tout du long)
    /// casse la série : on ne sait pas qu'elle a été tenue.
    static func semainesTenues(_ liste: [BilanDeSemaine], lundiCourant: Date,
                               enCours: (prevues: Int, faites: Int)?,
                               calendrier: Calendar = AdaptivePlanEngine.mondayCalendar) -> Int {
        var serie = 0
        if let enCours, enCours.prevues > 0, enCours.faites >= enCours.prevues { serie = 1 }
        var attendu = calendrier.date(byAdding: .weekOfYear, value: -1, to: lundiCourant) ?? lundiCourant
        for bilan in liste.sorted(by: { $0.lundi > $1.lundi }) {
            if bilan.lundi > attendu && !memeJour(bilan.lundi, attendu) { continue }
            guard memeJour(bilan.lundi, attendu), bilan.tenue else { break }
            serie += 1
            attendu = calendrier.date(byAdding: .weekOfYear, value: -1, to: attendu) ?? attendu
        }
        return serie
    }

    /// LES MÉDAILLES : un bloc par médaille, seulement quand il est terminé.
    ///
    /// Programme daté : la base, le spécifique et l'affûtage. La semaine allégée (`Récup`) au
    /// milieu d'un bloc lui appartient, elle ne le coupe pas en deux. Un bloc est terminé quand la
    /// semaine suivante du même programme est d'un autre bloc, ou quand le programme est fini.
    ///
    /// Programme sans date : un cycle de quatre semaines, terminé à sa quatrième.
    static func medailles(_ liste: [BilanDeSemaine], programmeEnCours: Date?) -> [MedailleDeBloc] {
        var resultat: [MedailleDeBloc] = []
        let parProgramme = Dictionary(grouping: liste) { $0.debutDuProgramme }
        for (debut, semaines) in parProgramme {
            let triees = semaines.sorted { $0.numero < $1.numero }
            let termine = programmeEnCours.map { !memeJour($0, debut) } ?? true
            if triees.first?.totalSemaines == nil {
                resultat += cycles(triees)
            } else {
                resultat += blocs(triees, programmeTermine: termine)
            }
        }
        return resultat.sorted { $0.premierLundi > $1.premierLundi }
    }

    private static func genre(_ bloc: String) -> MedailleDeBloc.Genre? {
        switch bloc {
        case AdaptivePlanEngine.TrainingBlock.base.rawValue: return .base
        case AdaptivePlanEngine.TrainingBlock.specifique.rawValue: return .specifique
        case AdaptivePlanEngine.TrainingBlock.affutage.rawValue: return .affutage
        default: return nil
        }
    }

    private static func blocs(_ semaines: [BilanDeSemaine], programmeTermine: Bool) -> [MedailleDeBloc] {
        var segments: [(MedailleDeBloc.Genre, [BilanDeSemaine])] = []
        for semaine in semaines {
            // Une semaine allégée prend le bloc de celle d'avant (ou, en tête, de celle d'après).
            let propre = genre(semaine.bloc)
            if let propre, let dernier = segments.last, dernier.0 == propre {
                segments[segments.count - 1].1.append(semaine)
            } else if let propre {
                segments.append((propre, [semaine]))
            } else if !segments.isEmpty {
                segments[segments.count - 1].1.append(semaine)
            } else {
                segments.append((.base, [semaine]))
            }
        }
        return segments.enumerated().compactMap { rang, segment in
            let estLeDernier = rang == segments.count - 1
            guard !estLeDernier || programmeTermine else { return nil }
            return medaille(segment.0, segment.1)
        }
    }

    private static func cycles(_ semaines: [BilanDeSemaine]) -> [MedailleDeBloc] {
        let parCycle = Dictionary(grouping: semaines) { ($0.numero - 1) / semainesParCycle }
        return parCycle.compactMap { index, semainesDuCycle in
            // Terminé à sa quatrième semaine enregistrée : un cycle à moitié couru n'a pas de médaille.
            guard semainesDuCycle.count >= semainesParCycle else { return nil }
            return medaille(.cycle(index + 1), semainesDuCycle.sorted { $0.numero < $1.numero })
        }
    }

    private static func medaille(_ genre: MedailleDeBloc.Genre, _ semaines: [BilanDeSemaine]) -> MedailleDeBloc? {
        guard let premiere = semaines.first else { return nil }
        return MedailleDeBloc(genre: genre, premierLundi: premiere.lundi, semaines: semaines.count,
                              prevues: semaines.map(\.prevues).reduce(0, +),
                              faites: semaines.map(\.faites).reduce(0, +),
                              tenues: semaines.filter(\.tenue).count)
    }

    /// Toutes les séances du plan faites, semaine en cours comprise.
    static func total(_ liste: [BilanDeSemaine], faitesCetteSemaine: Int) -> Int {
        liste.map(\.faites).reduce(0, +) + faitesCetteSemaine
    }

    /// Le dernier palier franchi, nil avant le premier.
    static func palier(pour total: Int) -> Int? { paliers.last { $0 <= total } }

    /// Le prochain palier à atteindre, nil au-delà du dernier.
    static func prochainPalier(apres total: Int) -> Int? { paliers.first { $0 > total } }

    /// Tout ce que l'app en montre, lu d'un coup sur le profil.
    struct Etat: Equatable {
        var semainesTenues: Int
        var total: Int
        var prochainPalier: Int?
        var medailles: [MedailleDeBloc]
        /// La semaine en cours est-elle déjà tenue ?
        var semaineTenue: Bool
        /// Aucune semaine enregistrée encore : la série et les médailles commencent avec cette version.
        var rienEncore: Bool
    }

    static func etat(_ profil: UserProfile, maintenant: Date = Demonstration.maintenant) -> Etat {
        let actif = profil.programPhase == .active
        let enCours = actif ? AdaptivePlanEngine.bilanDeLaSemaine(profil) : nil
        let lundi = PlanSemaineModele.lundi(de: maintenant)
        let somme = total(profil.bilans, faitesCetteSemaine: enCours?.faites ?? 0)
        return Etat(semainesTenues: semainesTenues(profil.bilans, lundiCourant: lundi, enCours: enCours),
                    total: somme,
                    prochainPalier: prochainPalier(apres: somme),
                    medailles: medailles(profil.bilans, programmeEnCours: actif ? profil.programStartDate : nil),
                    semaineTenue: enCours.map { $0.prevues > 0 && $0.faites >= $0.prevues } ?? false,
                    rienEncore: profil.bilans.isEmpty)
    }

    /// CE QUE LE RESSENTI QUI VIENT D'ÊTRE DONNÉ A CHANGÉ : une semaine qui devient tenue, un
    /// palier franchi. Comparé avant et après `applyDebrief`, pour ne célébrer qu'une fois.
    enum Celebration: Equatable {
        case semaineTenue(serie: Int)
        case palier(Int)
    }

    static func celebrations(avant: Etat, apres: Etat) -> [Celebration] {
        var resultat: [Celebration] = []
        if apres.semaineTenue && !avant.semaineTenue { resultat.append(.semaineTenue(serie: apres.semainesTenues)) }
        if let franchi = palier(pour: apres.total), franchi != palier(pour: avant.total) {
            resultat.append(.palier(franchi))
        }
        return resultat
    }

    private static func memeJour(_ a: Date, _ b: Date) -> Bool {
        abs(a.timeIntervalSince(b)) < 12 * 3600
    }
}
