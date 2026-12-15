import Foundation

/// L'AFFICHE DE LA COURSE, QUI SE CONSTRUIT (chantier « la signature », 14 décembre 2026).
///
/// La course visée devient une affiche à compléter : son grand chiffre (« 42 », « 8+8 », « M »)
/// est fait de cases, et chaque jour du plan en pose une. Le jour J, elle est complète ; après
/// l'arrivée, elle devient l'affiche de finisher, avec le temps.
///
/// # Un jour par case, et pas une séance
///
/// Une case par séance donnait soixante-dix cases pour un marathon : trop peu pour qu'on lise
/// « 42 » dans la mosaïque. Et compter les jours applique la règle de la série : un jour de
/// repos suivi est un jour du plan tenu, il remplit sa case comme une sortie.
///
/// # La règle, et pourquoi elle compte par semaine
///
/// Les semaines passées ne sont pas gardées séance par séance (seule la semaine en cours l'est,
/// voir `SessionMove`). Ce qu'on sait d'elles : les jours de course du plan, et les jours où il
/// y a eu une activité. Juger jour par jour mentirait dès qu'une séance a été déplacée : jeudi
/// vide, vendredi couru, et un trou le jeudi pour une semaine pourtant faite.
///
/// On compte donc PAR SEMAINE : autant de séances prévues que de jours de course, autant de faites
/// que de jours avec une activité (au plus autant que de prévues). Les séances manquantes font
/// des trous, posés sur les derniers jours de course sans activité de la semaine. Tout le reste
/// de la semaine passée est rempli : les jours de repos, et les jours où l'on a bougé.
///
/// La semaine en cours ne fait un trou que lorsqu'il ne reste plus de jour sans séance pour
/// rattraper la séance manquée : elle a pu être déplacée, pas sautée.
///
/// Aujourd'hui reste en attente tant qu'il n'y a pas d'activité. Demain et la suite sont à venir.
enum AfficheDeLaCourse {

    enum Jour: Equatable, Sendable {
        case suivi
        case manque
        case aujourdhui
        case aVenir
    }

    /// Les jours du plan, du premier jusqu'au jour de la course inclus, dans l'ordre.
    ///
    /// - `joursDeCourse` : 0 = lundi … 6 = dimanche, comme partout dans l'app.
    /// - `activites` : les débuts des sorties ; seul leur jour compte.
    static func jours(debut: Date, course: Date, joursDeCourse: [Int], activites: [Date],
                      maintenant: Date, calendrier: Calendar = .current) -> [Jour] {
        let premier = calendrier.startOfDay(for: debut)
        let dernier = calendrier.startOfDay(for: course)
        let aujourdhui = calendrier.startOfDay(for: maintenant)
        guard premier <= dernier else { return [] }

        var dates: [Date] = []
        var jour = premier
        while jour <= dernier {
            dates.append(jour)
            guard let suivant = calendrier.date(byAdding: .day, value: 1, to: jour) else { break }
            jour = suivant
        }
        let actifs = Set(activites.map { calendrier.startOfDay(for: $0) })
        let deCourse = Set(joursDeCourse)

        var etats: [Jour] = dates.map { d in
            if d > aujourdhui { return .aVenir }
            if d == aujourdhui { return actifs.contains(d) ? .suivi : .aujourdhui }
            return .suivi
        }

        // LA SEMAINE EN COURS N'EST PAS FINIE : une séance déplacée (`SessionMove`, « à demain »)
        // peut encore se courir sur un jour sans séance qui reste, aujourd'hui compris. Un tel jour
        // couru aujourd'hui est une séance faite ; un tel jour encore devant est une place pour la
        // rattraper. Sans cela, la séance de mardi déplacée à mercredi faisait un trou mardi.
        let lundiCourant = lundi(de: aujourdhui, calendrier: calendrier)
        let libresAVenir = dates.indices.filter {
            dates[$0] >= aujourdhui && lundi(de: dates[$0], calendrier: calendrier) == lundiCourant
                && !deCourse.contains(rangDansLaSemaine(dates[$0], calendrier: calendrier))
        }
        let rattrapeeAujourdhui = libresAVenir.contains { dates[$0] == aujourdhui && actifs.contains(dates[$0]) }
        let rattrapables = libresAVenir.count - (rattrapeeAujourdhui ? 1 : 0)

        // Les semaines passées (jusqu'à hier), une par une.
        let passes = dates.indices.filter { dates[$0] < aujourdhui }
        let parSemaine = Dictionary(grouping: passes) { indice -> Date in
            lundi(de: dates[indice], calendrier: calendrier)
        }
        for (lundiDeLaSemaine, indices) in parSemaine {
            let enCours = lundiDeLaSemaine == lundiCourant
            let courus = indices.filter { deCourse.contains(rangDansLaSemaine(dates[$0], calendrier: calendrier)) }
            let actives = indices.filter { actifs.contains(dates[$0]) }.count + (enCours && rattrapeeAujourdhui ? 1 : 0)
            let faites = min(actives, courus.count)
            var trous = max(0, courus.count - faites - (enCours ? rattrapables : 0))
            for indice in courus.sorted(by: >) where trous > 0 && !actifs.contains(dates[indice]) {
                etats[indice] = .manque
                trous -= 1
            }
        }
        return etats
    }

    /// Le grand chiffre de l'affiche. Rien sans distance connue : pas d'affiche plutôt qu'une
    /// affiche qui dirait autre chose que la course.
    static func etiquette(objectif: GoalType, distanceKm: Double?, formatTriathlon: TriathlonFormat?) -> String? {
        switch objectif {
        case .hyrox:
            return "8+8"
        case .triathlon:
            // Les catégories de la fédération : S, M, L, XL.
            switch formatTriathlon {
            case .sprint: return "S"
            case .olympique: return "M"
            case .half: return "L"
            case .longueDistance: return "XL"
            case nil: return nil
            }
        default:
            guard let distanceKm, distanceKm >= 1 else { return nil }
            return String(Int(distanceKm.rounded(.down)))
        }
    }

    static func suivis(_ jours: [Jour]) -> Int { jours.filter { $0 == .suivi }.count }

    // MARK: - Le calendrier

    /// 0 = lundi … 6 = dimanche.
    static func rangDansLaSemaine(_ date: Date, calendrier: Calendar) -> Int {
        (calendrier.component(.weekday, from: date) + 5) % 7
    }

    private static func lundi(de date: Date, calendrier: Calendar) -> Date {
        calendrier.date(byAdding: .day, value: -rangDansLaSemaine(date, calendrier: calendrier), to: date) ?? date
    }
}

// MARK: - Depuis le profil

extension AfficheDeLaCourse {
    /// Tout ce que l'affiche montre, prêt à dessiner.
    struct Etat: Equatable {
        let nom: String
        let date: Date
        let etiquette: String
        let jours: [Jour]
        /// Le temps de la course, quand une activité a été enregistrée le jour J.
        let temps: String?
    }

    /// L'affiche du programme en cours, ou rien : sans date de course, sans début de programme
    /// ou sans distance connue, il n'y a pas d'affiche à construire.
    ///
    /// - `activites` : les sorties depuis le début du programme (date, distance, durée).
    static func etat(objectif: GoalType, dateDeCourse: Date?, debut: Date?, joursDeCourse: [Int],
                     nomDeLaDistance: String, distanceKm: Double?, formatTriathlon: TriathlonFormat?,
                     activites: [(date: Date, distanceKm: Double, dureeSecondes: Int)],
                     maintenant: Date, calendrier: Calendar = .current) -> Etat? {
        guard objectif.periodiseVersUneDate, let dateDeCourse, let debut,
              let etiquette = etiquette(objectif: objectif, distanceKm: distanceKm, formatTriathlon: formatTriathlon)
        else { return nil }
        let jours = jours(debut: debut, course: dateDeCourse, joursDeCourse: joursDeCourse,
                          activites: activites.map(\.date), maintenant: maintenant, calendrier: calendrier)
        guard !jours.isEmpty else { return nil }
        // Le jour J, la plus longue activité de la journée est la course.
        let course = activites
            .filter { calendrier.isDate($0.date, inSameDayAs: dateDeCourse) }
            .max { $0.distanceKm < $1.distanceKm }
        return Etat(nom: nom(objectif: objectif, nomDeLaDistance: nomDeLaDistance, formatTriathlon: formatTriathlon),
                    date: dateDeCourse, etiquette: etiquette, jours: jours,
                    temps: course.map { chrono($0.dureeSecondes) })
    }

    static func nom(objectif: GoalType, nomDeLaDistance: String, formatTriathlon: TriathlonFormat?) -> String {
        switch objectif {
        case .hyrox: return String(localized: "HYROX")
        case .triathlon:
            guard let formatTriathlon else { return String(localized: "Triathlon") }
            return String(localized: "Triathlon \(formatTriathlon.title)")
        default:
            return nomDeLaDistance.isEmpty ? String(localized: "Ta course") : nomDeLaDistance
        }
    }

    /// « 3:58:12 », ou « 42:51 » sous l'heure.
    static func chrono(_ secondes: Int) -> String {
        let s = max(0, secondes)
        let (h, m, r) = (s / 3600, (s % 3600) / 60, s % 60)
        return h > 0
            ? String(format: "%d:%02d:%02d", locale: Locale.current, h, m, r)
            : String(format: "%d:%02d", locale: Locale.current, m, r)
    }
}
