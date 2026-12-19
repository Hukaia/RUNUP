import Foundation

/// LA SÉANCE TELLE QU'UNE MONTRE LA SUIT (plan des montres, étape 2, 15 décembre 2026).
///
/// Une montre Garmin ou COROS ne lit pas « 6 × 800 m, récup 1 min 30 » : elle suit une liste de
/// pas — un échauffement, une répétition de « effort sur une distance avec une allure cible, puis
/// récupération », un retour au calme — et vibre à chaque changement. Ce type est cette liste,
/// écrite une fois, indépendante de la marque. Le jour où un accès arrive (`DEMANDES_MONTRES.md`),
/// il ne reste qu'à l'encoder au format de l'API de la marque.
///
/// # Ce qui part sur la montre, et ce qui n'y part pas
///
/// - Seulement les séances qui se courent (route, trail). Le vélo, la natation, HYROX et le
///   renforcement attendent : COROS n'écrirait pas la natation ni le multisport, et une séance
///   de stations n'a pas d'allure à suivre.
/// - L'allure cible est une FOURCHETTE : l'allure du plan, plus ou moins une marge (5 s/km pour un
///   effort, 15 s/km pour une sortie facile). Une montre qui vibre dès 4:21 pour une cible de 4:20
///   apprend à l'ignorer.
/// - L'échauffement et le retour au calme n'ont pas de cible : on les court à l'aise, et la montre
///   n'a pas à le rappeler.
/// - Les durées : l'échauffement fait 10 minutes ; une répétition, sa distance ; une récupération,
///   sa distance si le plan en donne une, sinon 1 min 30 (comme la course en direct) ; le retour au
///   calme, ce qui reste de la séance, et au moins 5 minutes.
struct SeanceStructuree: Equatable {

    enum Intensite: Equatable {
        case echauffement, effort, recuperation, retourAuCalme, continu
    }

    enum Duree: Equatable {
        case temps(secondes: Int)
        case distance(metres: Int)
    }

    /// Une fourchette d'allure, en secondes par kilomètre : `rapide` < `lente`.
    struct Fourchette: Equatable {
        let rapide: Int
        let lente: Int
    }

    struct Pas: Equatable {
        let intensite: Intensite
        let duree: Duree
        let cible: Fourchette?
    }

    enum Element: Equatable {
        case pas(Pas)
        case repetition(fois: Int, pas: [Pas])
    }

    let nom: String
    let elements: [Element]

    static let echauffementSecondes = 10 * 60
    static let retourAuCalmeMinimalSecondes = 5 * 60
    static let recuperationParDefautSecondes = 90
    static let margeDEffort = 5
    static let margeFacile = 15

    /// La séance, prête pour une montre, ou rien quand elle ne se court pas (vélo, natation,
    /// HYROX, renforcement, repos) ou qu'elle n'a pas de durée.
    static func depuis(_ seance: WorkoutSession) -> SeanceStructuree? {
        guard seance.durationMinutes > 0 else { return nil }
        if let kind = seance.kind {
            guard !kind.estUnRenforcement, !kind.disciplines.isEmpty,
                  kind.disciplines.allSatisfy(\.wearsShoes),
                  !kind.rawValue.hasPrefix("hyrox")
            else { return nil }
        }
        let total = seance.durationMinutes * 60
        let allure = PaceModel.parseSecPerKm(seance.pace).map { Int($0.rounded()) }
        func fourchette(_ marge: Int) -> Fourchette? {
            allure.map { Fourchette(rapide: $0 - marge, lente: $0 + marge) }
        }

        // UN FRACTIONNÉ : échauffement, répétitions, retour au calme.
        if let intervalles = seance.intervals, !intervalles.estVide {
            let effort = Pas(intensite: .effort, duree: .distance(metres: intervalles.repMeters),
                             cible: fourchette(margeDEffort))
            let recuperation = Pas(intensite: .recuperation,
                                   duree: intervalles.recoveryMeters.map { .distance(metres: $0) }
                                       ?? .temps(secondes: recuperationParDefautSecondes),
                                   cible: nil)
            let secondesDEffort = allure.map { $0 * intervalles.repMeters / 1000 } ?? 0
            let secondesDeRecup = intervalles.recoveryMeters.map { m in
                allure.map { $0 * m * 4 / 3 / 1000 } ?? recuperationParDefautSecondes
            } ?? recuperationParDefautSecondes
            let travail = intervalles.reps * secondesDEffort + max(0, intervalles.reps - 1) * secondesDeRecup
            let retour = max(retourAuCalmeMinimalSecondes, total - echauffementSecondes - travail)
            // La dernière répétition n'a pas de récupération derrière elle : le retour au calme la
            // remplace. La montre suit donc (effort, récup) × (n − 1), puis un dernier effort.
            var elements: [Element] = [.pas(Pas(intensite: .echauffement,
                                                duree: .temps(secondes: echauffementSecondes), cible: nil))]
            if intervalles.reps > 1 {
                elements.append(.repetition(fois: intervalles.reps - 1, pas: [effort, recuperation]))
            }
            elements.append(.pas(effort))
            elements.append(.pas(Pas(intensite: .retourAuCalme, duree: .temps(secondes: retour), cible: nil)))
            return SeanceStructuree(nom: seance.displayTitle, elements: elements)
        }

        // UN TEMPO : un bloc soutenu entre un échauffement et un retour au calme.
        if seance.zone.contains("3") || seance.zone.contains("4") {
            let milieu = max(total - echauffementSecondes - retourAuCalmeMinimalSecondes, total / 2)
            let bords = (total - milieu) / 2
            return SeanceStructuree(nom: seance.displayTitle, elements: [
                .pas(Pas(intensite: .echauffement, duree: .temps(secondes: bords), cible: nil)),
                .pas(Pas(intensite: .effort, duree: .temps(secondes: milieu), cible: fourchette(margeDEffort))),
                .pas(Pas(intensite: .retourAuCalme, duree: .temps(secondes: total - milieu - bords), cible: nil)),
            ])
        }

        // UNE SORTIE CONTINUE : un seul pas, à l'allure du plan, avec une marge large.
        return SeanceStructuree(nom: seance.displayTitle, elements: [
            .pas(Pas(intensite: .continu, duree: .temps(secondes: total), cible: fourchette(margeFacile))),
        ])
    }

    /// La durée prévue, en secondes, quand chaque pas a une durée connue (les distances se
    /// convertissent à l'allure cible). Sert à vérifier qu'on n'envoie pas une séance plus longue
    /// que celle du plan.
    func dureeEstimee(allure secondesParKm: Int?) -> Int? {
        func secondes(_ pas: Pas) -> Int? {
            switch pas.duree {
            case .temps(let s): return s
            case .distance(let m): return secondesParKm.map { $0 * m / 1000 }
            }
        }
        var total = 0
        for element in elements {
            switch element {
            case .pas(let pas):
                guard let s = secondes(pas) else { return nil }
                total += s
            case .repetition(let fois, let pas):
                for p in pas {
                    guard let s = secondes(p) else { return nil }
                    total += fois * s
                }
            }
        }
        return total
    }
}

// MARK: - Le déroulé, en lignes lisibles (le rendez-vous du dimanche)

extension SeanceStructuree {

    /// Une ligne du déroulé : « Échauffement · 10 min », « 5 × », « 500 m · 4:56 à 5:06 /km ».
    /// `dansLaRepetition` : la ligne appartient au bloc répété juste au-dessus, et se décale.
    struct Ligne: Equatable, Identifiable {
        let id: Int
        let libelle: String
        let detail: String
        let intensite: Intensite?
        let dansLaRepetition: Bool
    }

    /// Le déroulé de la séance, dans l'ordre. Des mots du catalogue et des nombres formatés : rien
    /// n'est assemblé en cours de phrase.
    func lignes(locale: Locale = .current) -> [Ligne] {
        var resultat: [Ligne] = []
        func ajouter(_ pas: Pas, dansLaRepetition: Bool) {
            resultat.append(Ligne(id: resultat.count, libelle: Self.libelle(pas.intensite),
                                  detail: Self.detail(pas, locale: locale),
                                  intensite: pas.intensite, dansLaRepetition: dansLaRepetition))
        }
        // LA MONTRE ET LA PERSONNE NE LISENT PAS LA MÊME CHOSE. La montre suit (effort, récup) × 4
        // puis un dernier effort, parce que la récupération d'après le dernier n'existe pas. Écrit
        // tel quel, « 5 × 500 m » devenait « 4 fois » suivi d'un effort isolé : relevé sur les
        // captures du build 1794. À l'écran, une répétition suivie de son propre premier pas se
        // lit « 5 fois », et ce dernier pas n'est pas répété en dessous.
        var absorbe = false
        for (rang, element) in elements.enumerated() {
            switch element {
            case .pas(let pas):
                if absorbe { absorbe = false; continue }
                ajouter(pas, dansLaRepetition: false)
            case .repetition(let fois, let pas):
                var total = fois
                if rang + 1 < elements.count, case .pas(let suivant) = elements[rang + 1], suivant == pas.first {
                    total += 1
                    absorbe = true
                }
                resultat.append(Ligne(id: resultat.count, libelle: String(localized: "\(total) fois"),
                                      detail: "", intensite: nil, dansLaRepetition: false))
                pas.forEach { ajouter($0, dansLaRepetition: true) }
            }
        }
        return resultat
    }

    static func libelle(_ intensite: Intensite) -> String {
        switch intensite {
        case .echauffement: return String(localized: "Échauffement")
        case .effort: return String(localized: "Effort")
        case .recuperation: return String(localized: "Récupération")
        case .retourAuCalme: return String(localized: "Retour au calme")
        case .continu: return String(localized: "Allure continue")
        }
    }

    /// « 10 min · 6:03 à 6:33 /km », « 500 m · 4:56 à 5:06 /km », « 1 min 30 ».
    static func detail(_ pas: Pas, locale: Locale = .current) -> String {
        let duree: String
        switch pas.duree {
        case .temps(let secondes):
            let minutes = secondes / 60, reste = secondes % 60
            duree = reste == 0 ? String(localized: "\(minutes) min")
                               : String(localized: "\(minutes) min \(String(format: "%02d", reste))")
        case .distance(let metres):
            duree = metres < 1000
                ? String(localized: "\(metres) m")
                : String(format: "%.1f km", locale: locale, Double(metres) / 1000)
        }
        guard let cible = pas.cible else { return duree }
        let allure = String(localized: "\(PaceModel.formatDuration(Double(cible.rapide))) à \(PaceModel.formatDuration(Double(cible.lente))) /km")
        return duree + " · " + allure
    }
}
