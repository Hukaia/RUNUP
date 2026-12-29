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
