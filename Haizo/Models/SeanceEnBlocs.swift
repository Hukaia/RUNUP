import Foundation

/// LA SÉANCE DESSINÉE EN BLOCS (deuxième passe, 14 décembre 2026).
///
/// La fiche d'une séance la décrivait en lignes de texte. On ne voit pas un fractionné en lisant
/// « 6 × 800 m, récupération 1 min 30 » : on le voit quand l'effort est haut et court, la
/// récupération basse, et qu'ils alternent. Chaque bloc a la largeur de sa durée et la hauteur de
/// son intensité.
///
/// # Des durées estimées, et dites comme telles
///
/// Le plan donne les répétitions en mètres. Leur durée se déduit de l'allure cible (5:00 au
/// kilomètre quand il n'y en a pas) ; la récupération, de ses mètres à une allure plus lente d'un
/// tiers, ou 1 min 30 comme la course en direct ; l'échauffement fait 10 minutes ; le retour au
/// calme prend ce qui reste de la durée, et au moins 5 minutes. C'est un dessin de la séance, pas
/// un chronométrage : l'écran ne montre pas ces durées en chiffres.
enum SeanceEnBlocs {

    enum Nature: Equatable {
        case facile, recuperation, effort, soutenu
    }

    struct Bloc: Equatable {
        let nature: Nature
        let minutes: Double
        /// De 0 à 1.
        let hauteur: Double
    }

    static let echauffement: Double = 10
    static let retourAuCalmeMinimal: Double = 5
    static let recuperationParDefaut: Double = 1.5
    static let allureParDefaut: Double = 300
    static let ralentissementDeLaRecuperation: Double = 4.0 / 3.0

    static func hauteur(_ nature: Nature) -> Double {
        switch nature {
        case .facile: return 0.32
        case .recuperation: return 0.38
        case .soutenu: return 0.7
        case .effort: return 1
        }
    }

    /// Les blocs d'une séance, ou rien quand il n'y a rien à dessiner (repos, renforcement).
    static func blocs(dureeMinutes: Int, intervalles: IntervalStructure?, allure: String, zone: String,
                      estUnRenforcement: Bool) -> [Bloc] {
        guard dureeMinutes > 0, !estUnRenforcement else { return [] }
        let total = Double(dureeMinutes)
        func bloc(_ nature: Nature, _ minutes: Double) -> Bloc {
            Bloc(nature: nature, minutes: minutes, hauteur: hauteur(nature))
        }

        guard let intervalles, !intervalles.estVide else {
            // Continue : un bloc, à la hauteur de sa zone. Un tempo garde un échauffement et un
            // retour au calme, comme il se court.
            if zone.contains("3") || zone.contains("4") || zone.contains("5") {
                let milieu = max(total - echauffement - retourAuCalmeMinimal, total / 2)
                let bords = (total - milieu) / 2
                return [bloc(.facile, bords), bloc(.soutenu, milieu), bloc(.facile, bords)]
            }
            return [bloc(.facile, total)]
        }

        let secondesParKm = PaceModel.parseSecPerKm(allure) ?? allureParDefaut
        let repetition = intervalles.repKm * secondesParKm / 60
        let recuperation = intervalles.recoveryMeters.map {
            Double($0) / 1000 * secondesParKm * ralentissementDeLaRecuperation / 60
        } ?? recuperationParDefaut
        let travail = Double(intervalles.reps) * repetition + Double(max(0, intervalles.reps - 1)) * recuperation
        let retour = max(retourAuCalmeMinimal, total - echauffement - travail)

        var blocs = [bloc(.facile, echauffement)]
        for rang in 0..<intervalles.reps {
            blocs.append(bloc(.effort, repetition))
            if rang < intervalles.reps - 1 { blocs.append(bloc(.recuperation, recuperation)) }
        }
        blocs.append(bloc(.facile, retour))
        return blocs
    }
}
