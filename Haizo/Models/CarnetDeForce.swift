import Foundation

// MARK: - LE CARNET DE FORCE (28 décembre 2026)
//
// Strava a lancé en 2026 un carnet de musculation (séries, répétitions, charges) et une carte des
// muscles travaillés. Haizo prescrivait déjà les séances de force du programme HYROX, geste par
// geste, mais ne savait rien de ce qui avait été soulevé : la séance se cochait, et c'était tout.
//
// Ce carnet fait trois choses que celui de Strava ne fait pas :
// 1. **Il part de la prescription.** Les séries et répétitions du programme sont déjà écrites ; on
//    ne saisit que les kilos, et ce qui a différé.
// 2. **Il propose la charge du jour** : celle de la dernière fois, plus 2,5 kg si toutes les
//    répétitions prévues avaient été faites à chaque série. La surcharge progressive, la règle de
//    base de tout programme de force, appliquée sans qu'on ait à s'en souvenir.
// 3. **Il sert aussi les coureurs**, sur un jour de repos ou une séance libre : le catalogue
//    contient le renforcement qui protège les foulées (pont fessier, mollets, gainage…).
//
// Les exercices ont un identifiant STABLE (`ExerciceDeForce.id`) : c'est lui qui est enregistré,
// jamais le nom affiché, qui suit la langue du téléphone.

enum Muscle: String, CaseIterable, Codable, Identifiable {
    case pectoraux, epaules, bras, avantBras, abdominaux, dos, lombaires, fessiers, quadriceps, ischios, mollets

    var id: String { rawValue }

    var libelle: String {
        switch self {
        case .pectoraux: return String(localized: "Pectoraux")
        case .epaules: return String(localized: "Épaules")
        case .bras: return String(localized: "Bras")
        case .avantBras: return String(localized: "Avant-bras")
        case .abdominaux: return String(localized: "Abdominaux")
        case .dos: return String(localized: "Dos")
        case .lombaires: return String(localized: "Lombaires")
        case .fessiers: return String(localized: "Fessiers")
        case .quadriceps: return String(localized: "Quadriceps")
        case .ischios: return String(localized: "Ischio-jambiers")
        case .mollets: return String(localized: "Mollets")
        }
    }
}

struct ExerciceDeForce: Identifiable, Equatable {
    enum Unite: String, Codable, Equatable {
        case repetitions, repetitionsParCote, secondes, metres

        /// Le pas du compteur de la saisie : une répétition, cinq secondes, dix mètres.
        var pas: Int {
            switch self {
            case .repetitions, .repetitionsParCote: return 1
            case .secondes: return 5
            case .metres: return 10
            }
        }

        /// Ce qu'un exercice ajouté à la main propose d'emblée, faute de prescription.
        var objectifParDefaut: Int {
            switch self {
            case .repetitions: return 10
            case .repetitionsParCote: return 8
            case .secondes: return 30
            case .metres: return 40
            }
        }
    }

    let id: String
    let nom: String
    /// Les muscles PRINCIPAUX : ceux que la carte compte. Un squat travaille aussi le dos ; il ne
    /// le compte pas, sans quoi tout finirait par tout travailler.
    let muscles: [Muscle]
    /// Une charge a-t-elle un sens ? Non pour le gainage, les burpees, les suspensions.
    let avecCharge: Bool
    let unite: Unite
}

/// Une série faite : ENREGISTRÉE avec la séance (`RunRecord.series`).
struct SerieFaite: Codable, Equatable {
    var exercice: String
    var quantite: Int
    var chargeKg: Double?

    init(exercice: String, quantite: Int, chargeKg: Double? = nil) {
        self.exercice = exercice
        self.quantite = quantite
        self.chargeKg = chargeKg
    }

    /// Rien que des `decodeIfPresent` : voir `Session.swift`.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exercice = try c.decodeIfPresent(String.self, forKey: .exercice) ?? ""
        quantite = try c.decodeIfPresent(Int.self, forKey: .quantite) ?? 0
        chargeKg = try c.decodeIfPresent(Double.self, forKey: .chargeKg)
    }

    private enum CodingKeys: String, CodingKey { case exercice, quantite, chargeKg }
}

enum CarnetDeForce {

    // MARK: Le catalogue

    static let squat = ExerciceDeForce(id: "squat", nom: String(localized: "Squat"),
                                       muscles: [.quadriceps, .fessiers], avecCharge: true, unite: .repetitions)
    static let souleveRoumain = ExerciceDeForce(id: "souleve_roumain", nom: String(localized: "Soulevé de terre roumain"),
                                                muscles: [.ischios, .fessiers, .lombaires], avecCharge: true, unite: .repetitions)
    static let fentes = ExerciceDeForce(id: "fentes", nom: String(localized: "Fentes"),
                                        muscles: [.quadriceps, .fessiers], avecCharge: true, unite: .repetitionsParCote)
    static let developpe = ExerciceDeForce(id: "developpe", nom: String(localized: "Développé"),
                                           muscles: [.pectoraux, .epaules, .bras], avecCharge: true, unite: .repetitions)
    static let tirage = ExerciceDeForce(id: "tirage", nom: String(localized: "Tirage"),
                                        muscles: [.dos, .bras], avecCharge: true, unite: .repetitionsParCote)
    static let gainage = ExerciceDeForce(id: "gainage", nom: String(localized: "Gainage"),
                                         muscles: [.abdominaux], avecCharge: false, unite: .secondes)
    static let suspensions = ExerciceDeForce(id: "suspensions", nom: String(localized: "Suspensions"),
                                             muscles: [.avantBras, .dos], avecCharge: false, unite: .secondes)
    static let portDeCharges = ExerciceDeForce(id: "port_de_charges", nom: String(localized: "Port de charges"),
                                               muscles: [.avantBras, .abdominaux], avecCharge: true, unite: .metres)
    static let sautsEnLongueur = ExerciceDeForce(id: "sauts_en_longueur", nom: String(localized: "Sauts en longueur"),
                                                 muscles: [.quadriceps, .fessiers, .mollets], avecCharge: false, unite: .repetitions)
    static let burpees = ExerciceDeForce(id: "burpees", nom: String(localized: "Burpees"),
                                         muscles: [.pectoraux, .quadriceps], avecCharge: false, unite: .repetitions)
    static let appuis = ExerciceDeForce(id: "appuis", nom: String(localized: "Appuis"),
                                        muscles: [.mollets], avecCharge: false, unite: .secondes)
    static let pontFessier = ExerciceDeForce(id: "pont_fessier", nom: String(localized: "Pont fessier"),
                                             muscles: [.fessiers, .ischios], avecCharge: true, unite: .repetitions)
    static let mollets = ExerciceDeForce(id: "mollets", nom: String(localized: "Mollets debout"),
                                         muscles: [.mollets], avecCharge: true, unite: .repetitions)
    static let gainageLateral = ExerciceDeForce(id: "gainage_lateral", nom: String(localized: "Gainage latéral"),
                                                muscles: [.abdominaux], avecCharge: false, unite: .secondes)
    static let montees = ExerciceDeForce(id: "montees", nom: String(localized: "Montées sur banc"),
                                         muscles: [.quadriceps, .fessiers], avecCharge: true, unite: .repetitionsParCote)
    static let pompes = ExerciceDeForce(id: "pompes", nom: String(localized: "Pompes"),
                                        muscles: [.pectoraux, .bras], avecCharge: false, unite: .repetitions)

    static let tous: [ExerciceDeForce] = [
        squat, souleveRoumain, fentes, montees, pontFessier, mollets, developpe, pompes, tirage,
        gainage, gainageLateral, suspensions, portDeCharges, sautsEnLongueur, burpees, appuis,
    ]

    static func exercice(_ id: String) -> ExerciceDeForce? { tous.first { $0.id == id } }

    // MARK: La prescription du programme

    /// Un exercice prévu : combien de séries, de combien.
    struct Prevu: Equatable {
        let exercice: ExerciceDeForce
        let series: Int
        let quantite: Int
    }

    /// Les gestes de `TravailComplementaire.gestes`, DANS LEUR ORDRE, reliés au catalogue. La
    /// mobilité n'a rien à noter : nil à sa place, et le geste est ignoré.
    static func exercicesDuTravail(_ travail: ProgrammeHyrox.TravailComplementaire) -> [ExerciceDeForce?] {
        switch travail {
        case .forceDesJambes: return [squat, souleveRoumain, fentes, developpe, tirage, gainage]
        case .gripDosGainage: return [suspensions, portDeCharges, tirage, gainage]
        case .pliometrie: return [sautsEnLongueur, burpees, appuis]
        case .mobilite: return [nil, nil]
        }
    }

    /// Ce que la séance `kind` prévoit, prêt à noter. Vide pour toute séance sans geste de force.
    static func prevus(pour kind: SessionKind?, phase: PhaseHyrox) -> [Prevu] {
        guard let kind else { return [] }
        let gestes: [(nom: String, intention: String, prescription: PrescriptionHyrox)]
        let exercices: [ExerciceDeForce?]
        if let travail = ProgrammeHyrox.TravailComplementaire.pour(kind) {
            // La même lecture de la phase que la fiche de la séance (`SessionDetailSheet`) : le
            // carnet prévoit exactement ce que la fiche a montré.
            gestes = travail.gestes(phase: phase.estFacile ? .base : .specifique)
            exercices = exercicesDuTravail(travail)
        } else if kind == .hyroxForceEtStations {
            gestes = ProgrammeHyrox.gestesDeForceEtStations(phase: phase)
            exercices = exercicesDuTravail(.forceDesJambes)
        } else {
            return []
        }
        return zip(gestes, exercices).compactMap { geste, exercice in
            exercice.map { Prevu(exercice: $0, series: geste.prescription.series, quantite: geste.prescription.quantite) }
        }
    }

    // MARK: La charge du jour

    static let palierDeCharge: Double = 2.5

    /// La charge proposée pour `exercice` : celle de la dernière séance où il a été fait avec une
    /// charge, plus 2,5 kg si chaque série y avait atteint `objectif`. Nil sans précédent, ou pour
    /// un exercice sans charge.
    static func chargeProposee(_ exercice: ExerciceDeForce, objectif: Int,
                               seances: [(date: Date, series: [SerieFaite])], avant: Date) -> Double? {
        guard exercice.avecCharge else { return nil }
        let derniere = seances
            .filter { $0.date < avant }
            .sorted { $0.date > $1.date }
            .lazy
            .map { $0.series.filter { $0.exercice == exercice.id && ($0.chargeKg ?? 0) > 0 } }
            .first { !$0.isEmpty }
        guard let derniere, let charge = derniere.compactMap(\.chargeKg).max() else { return nil }
        let toutReussi = derniere.allSatisfy { $0.quantite >= objectif }
        return toutReussi ? charge + palierDeCharge : charge
    }

    /// « 4 × 8 à 40 kg » : la dernière fois, pour mémoire. Nil sans précédent.
    static func derniereFois(_ exercice: ExerciceDeForce,
                             seances: [(date: Date, series: [SerieFaite])], avant: Date) -> [SerieFaite]? {
        seances.filter { $0.date < avant }
            .sorted { $0.date > $1.date }
            .lazy
            .map { $0.series.filter { $0.exercice == exercice.id } }
            .first { !$0.isEmpty }
    }

    // MARK: La carte des muscles

    /// Les séries regroupées par exercice, dans l'ordre où ils ont été faits.
    static func parExercice(_ series: [SerieFaite]) -> [(exercice: ExerciceDeForce, series: [SerieFaite])] {
        var ordre: [String] = []
        var groupes: [String: [SerieFaite]] = [:]
        for serie in series {
            if groupes[serie.exercice] == nil { ordre.append(serie.exercice) }
            groupes[serie.exercice, default: []].append(serie)
        }
        return ordre.compactMap { id in exercice(id).map { (exercice: $0, series: groupes[id] ?? []) } }
    }

    /// La carte des Stats montre les sept derniers jours, et n'apparaît que pour qui a noté des
    /// séries dans les vingt-huit derniers.
    static let joursDeLaCarte = 7
    static let joursPourMontrerLaCarte = 28

    /// Les séries des séances datées entre `maintenant - jours` et `maintenant`.
    static func seriesRecentes(_ seances: [(date: Date, series: [SerieFaite])], jours: Int, maintenant: Date) -> [SerieFaite] {
        let debut = maintenant.addingTimeInterval(-Double(jours) * 86_400)
        return seances.filter { $0.date > debut && $0.date <= maintenant }.flatMap { $0.series }
    }

    /// Le nombre de séries par muscle principal, sur les séances données.
    static func seriesParMuscle(_ series: [SerieFaite]) -> [Muscle: Int] {
        var resultat: [Muscle: Int] = [:]
        for serie in series where serie.quantite > 0 {
            for muscle in exercice(serie.exercice)?.muscles ?? [] {
                resultat[muscle, default: 0] += 1
            }
        }
        return resultat
    }

    /// Quatre niveaux pour la carte : rien, un peu (1 à 4 séries), bien (5 à 9), beaucoup (10 et
    /// plus). Dix séries par muscle et par semaine est l'ordre de grandeur que la littérature sur
    /// l'hypertrophie retient comme volume utile ; au-delà, la carte n'a plus besoin de nuance.
    static func niveau(series: Int) -> Int {
        switch series {
        case ..<1: return 0
        case 1..<5: return 1
        case 5..<10: return 2
        default: return 3
        }
    }
}

extension RunRecord {
    /// Les séries de cette séance, vides si rien n'a été noté.
    var seriesNotees: [SerieFaite] { series ?? [] }
}

extension Array where Element == RunRecord {
    /// Les séances qui ont des séries notées, prêtes pour `CarnetDeForce`.
    var avecSeries: [(date: Date, series: [SerieFaite])] {
        compactMap { run in
            guard let s = run.series, !s.isEmpty else { return nil }
            return (date: run.date, series: s)
        }
    }
}
