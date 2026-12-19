import Foundation

/// LE RENDEZ-VOUS DU DIMANCHE (chantiers Ladder, 19 décembre 2026).
///
/// # D'où il vient
///
/// Chez Ladder, chaque dimanche, « The Drop » : le plan de la semaine tombe à heure fixe. Un
/// événement attendu, une raison d'ouvrir l'app, et le sentiment qu'un coach a préparé la semaine.
/// Haizo avait un bilan du dimanche, qui regardait en arrière, et une semaine qui apparaissait le
/// lundi sans que personne ne la présente.
///
/// # Ce qu'il montre
///
/// Le dimanche à partir de 18 h : la semaine qui vient, calculée par le moteur avec LES MÊMES
/// RÈGLES que celles qui la généreront lundi (`transitionDeSemaine` sur la semaine qui se termine,
/// puis `generateWeekSessions`). Ce qui est annoncé est ce qui arrivera, sauf si la séance du
/// dimanche soir change le ressenti de la semaine. Le mot du coach dit ce qui change et pourquoi,
/// la séance clé, et le compte à rebours de la course.
///
/// Les autres jours, l'écran reste ouvrable depuis la notification : il montre alors la semaine en
/// cours.
enum RendezVousDuDimanche {

    /// Le dimanche, à partir de 18 h : une heure avant l'ancien bilan, quand la semaine est faite.
    static let heure = 18
    static let dimanche = 6

    static func estOuvert(maintenant: Date, calendrier: Calendar = .current) -> Bool {
        AdaptivePlanEngine.weekdayIndex(for: maintenant, calendrier: calendrier) == dimanche
            && calendrier.component(.hour, from: maintenant) >= heure
    }

    /// Le dimanche 18 h de la semaine de `maintenant`, s'il est encore devant.
    static func prochain(maintenant: Date, calendrier: Calendar = .current) -> Date? {
        let lundi = PlanSemaineModele.lundi(de: maintenant, calendrier: calendrier)
        guard let jour = calendrier.date(byAdding: .day, value: dimanche, to: lundi),
              let envoi = calendrier.date(bySettingHour: heure, minute: 0, second: 0, of: jour),
              envoi > maintenant else { return nil }
        return envoi
    }

    // MARK: - La semaine présentée

    enum Mouvement: Equatable {
        /// Le palier monte : ressenti bon, séances faites.
        case monte
        /// Le palier descend : une semaine trop dure.
        case descend
        /// Même palier, semaine tenue.
        case stable
        /// Même palier parce que moins de la moitié des séances ont été faites.
        case retenu
        /// Une semaine blanche ou une longue pause : on repart en douceur.
        case reprise
        /// La semaine en cours, présentée un autre jour que le dimanche : rien à comparer.
        case enCours
    }

    struct Semaine: Equatable {
        var numero: Int
        var total: Int?
        var bloc: AdaptivePlanEngine.TrainingBlock
        /// Le bloc de la semaine qui se termine, pour dire quand on en change.
        var blocPrecedent: AdaptivePlanEngine.TrainingBlock?
        var mouvement: Mouvement
        var jours: [PlannedDay]
        var lundi: Date
        /// La semaine qui se termine : séances prévues et faites.
        var prevues: Int
        var faites: Int
        /// Semaines pleines entre ce lundi et celui de la course : 0, c'est la semaine de la course.
        var semainesAvantLaCourse: Int?

        var seances: Int { PlanSemaineModele.nombreDeSeances(jours) }
        var minutes: Int { jours.compactMap(\.session).map(\.durationMinutes).reduce(0, +) }
        var secondes: Int { minutes * 60 }
    }

    /// Le dimanche soir, la semaine qui vient. Nil hors d'un programme en cours, ou quand le
    /// programme se termine avec cette semaine-ci.
    static func aVenir(_ profil: UserProfile, maintenant: Date,
                       calendrier: Calendar = .current) -> Semaine? {
        guard profil.programPhase == .active else { return nil }
        let debut = profil.programStartDate ?? maintenant
        let forme = AdaptivePlanEngine.ProgramShape.compute(goal: profil.goalId, raceDate: profil.raceDate, from: debut)
        let suivante = profil.weekNumber + 1
        if let total = forme.totalWeeks, suivante > total { return nil }

        let bilan = AdaptivePlanEngine.bilanDeLaSemaine(profil)
        let transition = AdaptivePlanEngine.transitionDeSemaine(
            palier: profil.weekTier, sommeRPE: profil.weekRPESum, nombreRPE: profil.weekRPECount,
            seancesPrevues: bilan.prevues, seancesFaites: bilan.faites,
            semainesEcoulees: 1, premiereSemaine: profil.weekNumber == 1)
        let mouvement: Mouvement
        if transition.reprise {
            mouvement = .reprise
        } else if transition.palier > profil.weekTier {
            mouvement = .monte
        } else if transition.palier < profil.weekTier {
            mouvement = .descend
        } else if bilan.prevues > 0 && bilan.faites * 2 < bilan.prevues {
            mouvement = .retenu
        } else {
            mouvement = .stable
        }
        let lundiCourant = PlanSemaineModele.lundi(de: maintenant, calendrier: calendrier)
        let lundi = calendrier.date(byAdding: .day, value: 7, to: lundiCourant) ?? lundiCourant
        return Semaine(numero: suivante, total: forme.totalWeeks,
                       bloc: AdaptivePlanEngine.trainingBlock(forWeek: suivante, shape: forme),
                       blocPrecedent: AdaptivePlanEngine.trainingBlock(forWeek: profil.weekNumber, shape: forme),
                       mouvement: mouvement,
                       jours: AdaptivePlanEngine.generateWeekSessions(weekNumber: suivante, tier: transition.palier,
                                                                      profile: profil),
                       lundi: lundi, prevues: bilan.prevues, faites: bilan.faites,
                       semainesAvantLaCourse: semaines(de: lundi, jusqua: profil.raceDate, calendrier: calendrier))
    }

    /// La semaine en cours, quand l'écran s'ouvre un autre jour que le dimanche soir.
    static func enCours(_ profil: UserProfile, maintenant: Date,
                        calendrier: Calendar = .current) -> Semaine? {
        guard profil.programPhase == .active, !profil.weekSessions.isEmpty else { return nil }
        let debut = profil.programStartDate ?? maintenant
        let forme = AdaptivePlanEngine.ProgramShape.compute(goal: profil.goalId, raceDate: profil.raceDate, from: debut)
        let lundi = PlanSemaineModele.lundi(de: maintenant, calendrier: calendrier)
        return Semaine(numero: profil.weekNumber, total: forme.totalWeeks,
                       bloc: AdaptivePlanEngine.trainingBlock(forWeek: profil.weekNumber, shape: forme),
                       blocPrecedent: nil, mouvement: .enCours, jours: profil.weekSessions, lundi: lundi,
                       prevues: 0, faites: 0,
                       semainesAvantLaCourse: semaines(de: lundi, jusqua: profil.raceDate, calendrier: calendrier))
    }

    private static func semaines(de lundi: Date, jusqua course: Date?, calendrier: Calendar) -> Int? {
        guard let course else { return nil }
        let lundiDeLaCourse = PlanSemaineModele.lundi(de: course, calendrier: calendrier)
        guard let jours = calendrier.dateComponents([.day], from: lundi, to: lundiDeLaCourse).day, jours >= 0
        else { return nil }
        return jours / 7
    }

    /// La séance qui compte le plus : le premier fractionné, sinon la plus longue des sorties
    /// longues, sinon aucune.
    static func seanceCle(_ jours: [PlannedDay]) -> PlannedDay? {
        let triee = jours.sorted { $0.weekday < $1.weekday }
        if let fractionne = triee.first(where: { $0.session?.isIntervalSession == true }) { return fractionne }
        return triee
            .filter { $0.session?.kind == .longRun || $0.session?.kind == .specificLongRun }
            .max { ($0.session?.durationMinutes ?? 0) < ($1.session?.durationMinutes ?? 0) }
    }

    // MARK: - Le mot du coach

    /// Deux à quatre phrases entières du catalogue, jamais assemblées en cours de phrase.
    static func motDuCoach(_ semaine: Semaine, calendrier: Calendar = .current) -> String {
        var phrases: [String] = []
        switch semaine.mouvement {
        case .monte:
            phrases.append(String(localized: "Tu as tenu ta semaine, et tes ressentis étaient bons : je monte d'un cran."))
        case .descend:
            phrases.append(String(localized: "Ta semaine a été dure : je baisse d'un cran pour que tu récupères."))
        case .stable:
            phrases.append(String(localized: "Ta semaine est faite. On garde le même niveau."))
        case .retenu:
            phrases.append(String(localized: "Moins de la moitié des séances faites cette semaine : je garde le même niveau, sans monter."))
        case .reprise:
            phrases.append(String(localized: "On repart en douceur : séances plus courtes, et pas de fractionné."))
        case .enCours:
            break
        }
        if semaine.bloc != semaine.blocPrecedent {
            switch semaine.bloc {
            case .specifique:
                phrases.append(String(localized: "On entre dans le bloc spécifique : les séances se rapprochent de l'allure de ta course."))
            case .affutage:
                phrases.append(String(localized: "Début de l'affûtage : moins de volume, pour arriver frais le jour J."))
            case .deload:
                phrases.append(String(localized: "Semaine de récupération : moins de volume, pour mieux repartir."))
            case .base:
                break
            }
        }
        if semaine.mouvement != .reprise, let cle = seanceCle(semaine.jours), let seance = cle.session {
            let jour = nomDuJour(cle.weekday, calendrier: calendrier)
            phrases.append(String(localized: "La séance clé : \(jour), \(seance.displayTitle)."))
        }
        switch semaine.semainesAvantLaCourse {
        case .some(0):
            phrases.append(String(localized: "C'est la semaine de ta course."))
        case .some(1):
            phrases.append(String(localized: "Plus qu'une semaine avant ta course."))
        case let .some(n) where n > 1:
            phrases.append(String(localized: "Plus que \(n) semaines avant ta course."))
        default:
            break
        }
        return phrases.joined(separator: " ")
    }

    /// « lundi », « Wednesday », « miércoles »… dans la langue de l'appareil, avec SA casse : le
    /// français et l'espagnol l'écrivent en minuscules, l'anglais avec une capitale. Le forcer en
    /// minuscules donnait « The key session: wednesday ». `indice` : 0 = lundi.
    static func nomDuJour(_ indice: Int, calendrier: Calendar = .current) -> String {
        let symboles = calendrier.standaloneWeekdaySymbols
        let rang = (indice + 1) % 7
        return symboles.indices.contains(rang) ? symboles[rang] : ""
    }

    // MARK: - Une fois par dimanche

    /// Le rendez-vous s'ouvre de lui-même la première fois que l'app passe au premier plan le
    /// dimanche soir, et plus ensuite. Dans les préférences de l'appareil : c'est l'état de CE
    /// téléphone, rien à sauvegarder.
    static let cleDesPreferences = "rendezVous.vuLe"

    /// Aucun jour n'est « aujourd'hui » dans une semaine qui n'a pas commencé.
    static let aucunJour = -1

    static func vuLe(_ preferences: UserDefaults = .standard) -> Date? {
        preferences.object(forKey: cleDesPreferences) as? Date
    }

    static func marquerVu(_ maintenant: Date, preferences: UserDefaults = .standard) {
        preferences.set(maintenant, forKey: cleDesPreferences)
    }

    static func doitSOuvrirSeul(vuLe: Date?, maintenant: Date, calendrier: Calendar = .current) -> Bool {
        guard estOuvert(maintenant: maintenant, calendrier: calendrier) else { return false }
        guard let vuLe else { return true }
        return !calendrier.isDate(vuLe, inSameDayAs: maintenant)
    }
}
