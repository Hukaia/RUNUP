import Foundation

/// LE MATÉRIEL QU'ON A POUR S'ENTRAÎNER AU HYROX (refonte du 14 décembre 2026, deuxième lot).
///
/// Le programme prescrit les huit stations de l'épreuve : SkiErg, sleds, rameur, sac, wall balls.
/// Peu de salles ont tout, et personne n'a de sled à la maison. Une séance qui demande un sled à
/// quelqu'un qui n'en a pas n'est pas faite, ou faite au hasard. Charlotte a choisi de DEMANDER à
/// chacun ; la réponse change les stations qu'on ne peut pas faire en un geste qui travaille la
/// même chose, avec ce qu'on a.
///
/// Sans réponse (un profil d'avant cette question, ou quelqu'un qui ne l'a pas remplie), le
/// programme reste celui d'une salle équipée : c'est ce qu'il prescrivait jusque-là, et on ne
/// devine pas.
enum MaterielHyrox: String, CaseIterable, Identifiable, Codable {
    case salleHyrox
    case salleClassique
    case maison

    var id: String { rawValue }

    var titre: String {
        switch self {
        case .salleHyrox: return String(localized: "Une salle équipée HYROX")
        case .salleClassique: return String(localized: "Une salle classique")
        case .maison: return String(localized: "À la maison")
        }
    }

    var precision: String {
        switch self {
        case .salleHyrox: return String(localized: "SkiErg, rameur, sleds, sac, wall balls : les vraies stations")
        case .salleClassique: return String(localized: "barres, haltères, kettlebells, rameur, sans sled ni SkiErg")
        case .maison: return String(localized: "des haltères ou un sac à dos lesté, un élastique")
        }
    }

    /// Le matériel du profil, ou la salle équipée quand il n'a pas répondu.
    static func du(_ profil: UserProfile) -> MaterielHyrox {
        profil.hyroxMateriel.flatMap(MaterielHyrox.init(rawValue:)) ?? .salleHyrox
    }
}

/// CE QUI REMPLACE UNE STATION QU'ON N'A PAS : un geste qui travaille la même chose.
struct RemplacementDeStation: Equatable, Sendable {
    /// Comment la quantité de la station se traduit dans le geste de remplacement.
    enum Mesure: Equatable, Sendable {
        /// La même distance ou le même nombre de répétitions (fentes, port de charges, thrusters).
        case memeQuantite
        /// Le temps que prendrait la station : pour un ergomètre remplacé par un geste sans compteur.
        case memeTemps
        /// Dix tirages par bras pour chaque aller de sled pull.
        case tiragesParAller
    }

    let nom: String
    /// Ce qu'on remplace et comment, en une phrase.
    let consigne: String
    let mesure: Mesure
}

extension ProgrammeHyrox.Station {
    /// Le remplacement de cette station avec ce matériel, ou nil quand on peut la faire telle quelle.
    func remplacement(_ materiel: MaterielHyrox) -> RemplacementDeStation? {
        switch (materiel, self) {
        case (.salleHyrox, _), (_, .burpeeBroadJumps):
            return nil
        case (.salleClassique, .rameur), (.salleClassique, .farmersCarry), (.salleClassique, .wallBalls):
            return nil
        case (.salleClassique, .skiErg):
            return RemplacementDeStation(
                nom: String(localized: "Rameur"),
                consigne: String(localized: "à la place du SkiErg : la même distance, en tirant fort avec le dos"),
                mesure: .memeQuantite)
        case (.salleClassique, .sledPush):
            return RemplacementDeStation(
                nom: String(localized: "Fentes marchées lestées"),
                consigne: String(localized: "à la place du sled push : un haltère dans chaque main, la distance des allers"),
                mesure: .memeQuantite)
        case (.salleClassique, .sledPull):
            return RemplacementDeStation(
                nom: String(localized: "Rowing lourd"),
                consigne: String(localized: "à la place du sled pull : à la barre ou à un bras avec un haltère, lourd et sans à-coups"),
                mesure: .tiragesParAller)
        case (.salleClassique, .fentesSandbag):
            return RemplacementDeStation(
                nom: String(localized: "Fentes avec une barre"),
                consigne: String(localized: "à la place du sac : la barre sur les épaules ou un haltère contre la poitrine, la même distance"),
                mesure: .memeQuantite)
        case (.maison, .skiErg):
            return RemplacementDeStation(
                nom: String(localized: "Tirages à l'élastique"),
                consigne: String(localized: "à la place du SkiErg : bras tendus, de haut en bas, le temps que prendrait la station"),
                mesure: .memeTemps)
        case (.maison, .sledPush):
            return RemplacementDeStation(
                nom: String(localized: "Fentes marchées lestées"),
                consigne: String(localized: "à la place du sled push : un sac à dos lesté ou des haltères, la distance des allers"),
                mesure: .memeQuantite)
        case (.maison, .sledPull):
            return RemplacementDeStation(
                nom: String(localized: "Rowing avec un sac lesté"),
                consigne: String(localized: "à la place du sled pull : buste penché, dos plat, tire le sac vers le ventre"),
                mesure: .tiragesParAller)
        case (.maison, .rameur):
            return RemplacementDeStation(
                nom: String(localized: "Squats sautés"),
                consigne: String(localized: "à la place du rameur : des séries courtes, le temps que prendrait la station"),
                mesure: .memeTemps)
        case (.maison, .farmersCarry):
            return RemplacementDeStation(
                nom: String(localized: "Port de charges"),
                consigne: String(localized: "à la place du farmers carry : deux sacs lestés, deux bidons ou deux haltères, la même distance"),
                mesure: .memeQuantite)
        case (.maison, .fentesSandbag):
            return RemplacementDeStation(
                nom: String(localized: "Fentes avec un sac à dos lesté"),
                consigne: String(localized: "à la place du sac : le sac à dos sur les épaules, la même distance"),
                mesure: .memeQuantite)
        case (.maison, .wallBalls):
            return RemplacementDeStation(
                nom: String(localized: "Thrusters"),
                consigne: String(localized: "à la place des wall balls : squat complet puis bras tendus au-dessus de la tête, avec un sac ou des haltères"),
                mesure: .memeQuantite)
        }
    }

    /// Le nom à afficher : celui du remplacement quand il y en a un.
    func nom(_ materiel: MaterielHyrox) -> String {
        remplacement(materiel)?.nom ?? nom
    }

    /// Une quantité de la station, traduite pour ce matériel : « 250 m » au SkiErg devient « 70 s »
    /// de tirages à l'élastique, deux allers de sled pull deviennent « 20 par bras » de rowing.
    func texte(quantite q: Int, materiel: MaterielHyrox) -> String {
        guard let r = remplacement(materiel) else { return texte(quantite: q) }
        switch r.mesure {
        case .memeQuantite:
            // Les allers d'un sled deviennent une distance de fentes : 50 m pour quatre allers.
            if deLEpreuve.unite == .allers {
                let longueurDUnAller = Double(ChargesHyrox.Format.sledTotalM) / Double(ChargesHyrox.Format.sledAllers)
                let metres = Int((Double(q) * longueurDUnAller).rounded())
                return String(localized: "\(metres) m")
            }
            return texte(quantite: q)
        case .memeTemps:
            let secondes = Int((Double(q) * secondesParUnite / 5).rounded()) * 5
            return String(localized: "\(max(secondes, 15)) s")
        case .tiragesParAller:
            return String(localized: "\(q * 10) par bras")
        }
    }
}
