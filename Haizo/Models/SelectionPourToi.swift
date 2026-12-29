import Foundation

/// « POUR TOI », LA PREMIÈRE PAGE DE L'ONGLET COURSES (29 décembre 2026).
///
/// La page montrait un itinéraire partagé, quand il y en avait un près d'elle, puis une rangée des
/// courses les plus proches dans le temps, de n'importe quel pays. Loin d'un itinéraire publié, il
/// restait une phrase et trois tuiles : « je trouve que cette page est très vide ». Ce qui se choisit
/// ici, sans écran : quelles courses mettre devant elle, et dans quel ordre.
enum SelectionPourToi {
    /// Une rangée qui défile : au-delà, « Tout voir » mène au calendrier entier.
    static let coursesParRangee = 12
    /// Les clubs posés sur la page ; les autres sont sous le filtre « Clubs ».
    static let clubsMontres = 3

    /// TA COURSE, en tête de page : la plus proche de celles qu'elle prépare. Une course déjà passée
    /// ne s'y affiche pas (le serveur n'en rend pas, mais la veille est acceptée à la création).
    static func taCourse(_ miennes: [RaceEvent]) -> RaceEvent? {
        miennes.filter { ($0.joursRestants ?? -1) >= 0 }
            .min { ($0.joursRestants ?? .max) < ($1.joursRestants ?? .max) }
    }

    /// « J-96 », ou « Aujourd'hui » le jour même : le chiffre en très grand de la carte « Ta course ».
    static func decompte(_ course: RaceEvent) -> String {
        guard let jours = course.joursRestants, jours > 0 else { return String(localized: "Aujourd'hui") }
        return String(localized: "J-\(jours)")
    }

    /// LA RANGÉE DE SON OBJECTIF : son titre, et les courses qui le servent. Une personne qui prépare un
    /// HYROX veut voir les HYROX à venir, pas les semis ; une traileuse, les trails. Sur route, la
    /// catégorie de sa distance. `nil` quand l'objectif ne vise aucune course (reprendre, maigrir).
    static func pourTonObjectif(_ courses: [RaceEvent], objectif: GoalType,
                                objectifKm: Double?) -> (titre: String, courses: [RaceEvent])? {
        let trouvees: [RaceEvent]
        let titre: String
        switch objectif {
        case .hyrox:
            titre = String(localized: "HYROX à venir")
            trouvees = courses.filter { $0.discipline == "hyrox" }
        case .ultraTrail:
            titre = String(localized: "Trails à venir")
            trouvees = courses.filter { $0.discipline == "trail" }
        case .triathlon:
            titre = String(localized: "Triathlons à venir")
            trouvees = courses.filter { $0.discipline == "triathlon" }
        case .duathlon:
            titre = String(localized: "Duathlons à venir")
            trouvees = courses.filter { $0.discipline == "duathlon" }
        default:
            titre = String(localized: "À ta distance")
            trouvees = aTaDistance(courses, objectifKm: objectifKm)
        }
        let rangee = Array(trouvees.prefix(coursesParRangee))
        return rangee.isEmpty ? nil : (titre, rangee)
    }

    /// LES COURSES DE SA DISTANCE : celles qui proposent la CATÉGORIE de son objectif (« semi »,
    /// « 10 km »), pas la distance au mètre près, parce qu'un organisateur écrit 21 km, 21,1 ou
    /// 21,0975 pour le même semi. Rien sans objectif de distance, ni pour une distance hors catégorie :
    /// « autres » rassemblerait des courses sans rapport entre elles.
    static func aTaDistance(_ courses: [RaceEvent], objectifKm: Double?) -> [RaceEvent] {
        guard let objectifKm, let categorie = FiltreDeDistance.categorie(de: objectifKm),
              categorie != .autres else { return [] }
        return Array(courses.filter { $0.aUnFormat(categorie) }.prefix(coursesParRangee))
    }

    /// LES AUTRES COURSES À VENIR : sans celles déjà montrées plus haut, celles de son pays d'abord.
    /// Dans chaque groupe, l'ordre du serveur, c'est-à-dire la date. Le pays est celui des réglages du
    /// téléphone (un code ISO, comme celui des courses) : une personne en France voyait en tête la San
    /// Silvestre de Madrid parce qu'elle tombait deux jours plus tôt qu'une course française.
    static func aVenir(_ courses: [RaceEvent], sauf dejaMontrees: [RaceEvent], pays: String?) -> [RaceEvent] {
        let exclues = Set(dejaMontrees.map(\.id))
        let restantes = courses.filter { !exclues.contains($0.id) }
        guard let pays, !pays.isEmpty else { return Array(restantes.prefix(coursesParRangee)) }
        let ici = restantes.filter { $0.country == pays }
        let ailleurs = restantes.filter { $0.country != pays }
        return Array((ici + ailleurs).prefix(coursesParRangee))
    }
}
