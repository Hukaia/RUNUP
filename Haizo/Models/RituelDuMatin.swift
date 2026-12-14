import Foundation

/// LE RITUEL DU MATIN : une question, trois réponses, et la séance du jour qui s'y plie.
///
/// # Pourquoi il existe (chantier « la signature », 14 décembre 2026)
///
/// L'app adaptait déjà la séance du jour à une nuit courte (Apple Santé) ou à une séance jugée
/// trop dure la veille : `applySameDayAdjustmentIfNeeded`. Mais personne ne pouvait le DIRE.
/// Quelqu'un sans montre, ou réveillé d'une bonne nuit avec des jambes lourdes, n'avait aucun
/// moyen d'alléger sa journée sans passer par le coach. Et l'app n'avait aucune raison d'être
/// ouverte un jour où l'on ne court pas.
///
/// La réponse est un toucher, une fois par jour : « Pleine forme », « Ça va », « Coup de mou ».
///
/// # Ce que chaque réponse fait, et ce qu'elle ne fait pas
///
/// - **Coup de mou** pose l'allègement du jour (`AllegementDuJour`), le MÊME que la nuit courte :
///   une séance de qualité perd son fractionné et passe en allure confort, une séance souple est
///   raccourcie. La règle n'est pas recopiée, elle est appelée. Le reste de la semaine ne bouge
///   pas. Si la séance était déjà allégée (nuit courte), rien ne s'ajoute : deux allègements le
///   même jour ne valent pas une séance deux fois plus courte.
/// - **Ça va** et **Pleine forme** ne changent rien. « Pleine forme » NE RALLONGE PAS la séance :
///   le plan est construit pour progresser sans blesser, et une bonne matinée n'est pas une
///   raison d'en faire plus que ce qu'il prévoit. La réponse est notée, et le coach le dit.
/// - Changer d'avis (« Coup de mou » puis « Ça va ») retire l'allègement qu'on avait posé, et
///   seulement celui-là : celui d'une nuit courte reste, il ne vient pas de la réponse.
///
/// # Ce qui n'est PAS demandé
///
/// Rien à Apple Santé. La forme du jour, c'est la personne qui la dit, et elle reste dans l'app :
/// elle n'est ni sauvegardée (voir `Sauvegarde.nonSauvegardees`), ni envoyée au serveur, sinon
/// comme un compte anonyme dans la mesure d'audience (`morning_checkin`).
enum FormeDuMatin: String, Codable, CaseIterable, Sendable {
    case pleineForme
    case caVa
    case coupDeMou

    /// La valeur envoyée à la mesure, dans une liste fermée.
    var mesure: String {
        switch self {
        case .pleineForme: return "pleine_forme"
        case .caVa: return "ca_va"
        case .coupDeMou: return "coup_de_mou"
        }
    }
}

/// La réponse du jour, et le jour où elle a été donnée.
struct ReponseDuMatin: Codable, Equatable, Sendable {
    var le: Date
    var forme: FormeDuMatin
    /// Ce que la réponse a fait à la séance — ce que le coach redit sur l'accueil.
    var effet: RituelDuMatin.Effet

    init(le: Date, forme: FormeDuMatin, effet: RituelDuMatin.Effet) {
        self.le = le
        self.forme = forme
        self.effet = effet
    }

    func donnee(le jour: Date, calendrier: Calendar = .current) -> Bool {
        calendrier.isDate(le, inSameDayAs: jour)
    }

    /// Rien que des `decodeIfPresent` : la structure est ENREGISTRÉE dans `UserProfile`, et le
    /// décodeur de SwiftData arrête le processus sur un `decode` dont la clé manque (la règle est
    /// en tête de `Session.swift`). Une réponse dont on a perdu le jour n'est la réponse d'aucun
    /// jour : `.distantPast`, donc la question se repose. Une réponse illisible vaut « Ça va »,
    /// la seule qui ne change rien.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        le = try c.decodeIfPresent(Date.self, forKey: .le) ?? .distantPast
        forme = (try? c.decodeIfPresent(FormeDuMatin.self, forKey: .forme)) ?? .caVa
        effet = (try? c.decodeIfPresent(RituelDuMatin.Effet.self, forKey: .effet)) ?? .inchangee
    }

    private enum CodingKeys: String, CodingKey {
        case le, forme, effet
    }
}

enum RituelDuMatin {
    /// La mention posée sur la séance allégée par un « Coup de mou ». Une clé française du
    /// catalogue, traduite à l'affichage comme les autres raisons d'`AllegementDuJour`. C'est
    /// aussi ce qui reconnaît, au moment de changer d'avis, l'allègement qui vient de la réponse.
    static let raisonDuCoupDeMou = "Allégée · coup de mou"

    /// Ce que la réponse a fait à la séance du jour. C'est ce que le coach raconte ensuite, et
    /// c'est gardé avec la réponse : l'accueil le redit toute la journée, même après une relance.
    enum Effet: String, Codable, Equatable, Sendable {
        /// La séance de qualité a perdu son fractionné et passe en allure confort.
        case allegeeQualite = "allegee_qualite"
        /// La séance souple a été raccourcie.
        case allegeeSouple = "allegee_souple"
        /// Elle l'était déjà ce matin (nuit courte, séance dure la veille) : rien de plus.
        case dejaAllegee = "deja_allegee"
        /// L'allègement d'un « Coup de mou » précédent a été retiré : la séance prévue revient.
        case retablie
        /// Rien à changer.
        case inchangee
        /// Pas de séance aujourd'hui, ou elle est déjà faite : la réponse est seulement notée.
        case rienAAdapter = "rien"

        /// La valeur envoyée à la mesure, dans une liste fermée : la valeur brute.
        var mesure: String { rawValue }
    }

    /// La question se pose-t-elle aujourd'hui ?
    ///
    /// Sur un plan en cours ou en course libre, un jour qui porte une séance pas encore faite, et
    /// tant qu'on n'a pas répondu. Pas un jour de repos : la réponse n'y changerait rien, et une
    /// question dont la réponse ne sert à rien apprend à ne plus répondre.
    static func doitDemander(phase: ProgramPhase, aUneSeance: Bool, faite: Bool,
                             reponse: ReponseDuMatin?, maintenant: Date,
                             calendrier: Calendar = .current) -> Bool {
        guard phase == .active || phase == .freerun else { return false }
        guard aUneSeance, !faite else { return false }
        return !(reponse?.donnee(le: maintenant, calendrier: calendrier) ?? false)
    }

    /// Ce que le coach dit après la réponse. Des clés du catalogue, en français.
    static func motDuCoach(forme: FormeDuMatin, effet: Effet) -> String {
        switch (forme, effet) {
        case (_, .allegeeQualite):
            return String(localized: "Coup de mou noté. Ta séance passe en allure confort, sans fractionné. Le reste de ta semaine ne bouge pas.")
        case (_, .allegeeSouple):
            return String(localized: "Coup de mou noté. J'ai raccourci ta séance : garde une allure confort.")
        case (_, .dejaAllegee):
            return String(localized: "C'est noté. Ta séance était déjà allégée ce matin, on n'en retire pas plus.")
        case (_, .retablie):
            return String(localized: "C'est noté. Ta séance prévue est revenue.")
        case (.pleineForme, _):
            return String(localized: "Belle énergie. Mets-la dans la séance prévue, sans en rajouter : c'est elle qui te fait progresser.")
        case (.coupDeMou, _):
            return String(localized: "Coup de mou noté. Écoute-toi aujourd'hui.")
        case (.caVa, _):
            return String(localized: "Noté. Ta séance reste celle prévue.")
        }
    }
}

extension AdaptivePlanEngine {

    /// Enregistre la réponse du matin et adapte la séance du jour. Voir `RituelDuMatin`.
    ///
    /// L'allègement est posé comme ENTRÉE du générateur (`allegementDuJour`), jamais écrit dans la
    /// séance : c'est ce qui le fait survivre à une régénération de la semaine. Sur un plan en
    /// cours, la semaine est régénérée ici. En course libre, la séance du jour se recalcule à
    /// l'affichage (`CourseLibre.duJour`, qui lit le même allègement) : c'est à l'appelant de la
    /// rafraîchir.
    @discardableResult
    static func repondreAuMatin(_ forme: FormeDuMatin, profile: UserProfile,
                                maintenant: Date = .now,
                                calendrier: Calendar = .current) -> RituelDuMatin.Effet {
        let jour = calendrier.startOfDay(for: maintenant)
        let effet = effetDuMatin(forme, profile: profile, jour: jour, calendrier: calendrier)
        profile.reponseDuMatin = ReponseDuMatin(le: jour, forme: forme, effet: effet)
        switch effet {
        case .allegeeQualite, .allegeeSouple:
            profile.allegementDuJour = AllegementDuJour(le: jour, raison: RituelDuMatin.raisonDuCoupDeMou)
        case .retablie:
            profile.allegementDuJour = nil
        case .dejaAllegee, .inchangee, .rienAAdapter:
            return effet
        }
        if profile.programPhase == .active { applyProgramSettingsChange(profile) }
        return effet
    }

    /// La décision seule, sans rien écrire.
    private static func effetDuMatin(_ forme: FormeDuMatin, profile: UserProfile, jour: Date,
                                     calendrier: Calendar) -> RituelDuMatin.Effet {
        let seance = profile.todaySession
        guard profile.programPhase == .active || profile.programPhase == .freerun,
              seance.durationMinutes > 0, !profile.seanceDoneToday,
              // LE JOUR DE LA COURSE NE S'ALLÈGE PAS : la course a lieu, quelle que soit la forme.
              seance.kind != .raceDay
        else { return .rienAAdapter }
        let allegementDuJour = profile.allegementDuJour.flatMap {
            $0.sApplique(a: jour, calendrier: calendrier) ? $0 : nil
        }
        switch forme {
        case .coupDeMou:
            // La même réponse redonnée : le coach redit ce qu'il avait dit, sans « déjà allégée »
            // pour un allègement qui vient de cette même réponse.
            if allegementDuJour?.raison == RituelDuMatin.raisonDuCoupDeMou {
                if let avant = profile.reponseDuMatin?.effet, avant == .allegeeQualite || avant == .allegeeSouple {
                    return avant
                }
                return .allegeeSouple
            }
            // Déjà allégée par une nuit courte ou une séance dure la veille : rien de plus.
            guard allegementDuJour == nil else { return .dejaAllegee }
            // La même question que l'allègement se pose, sur la séance qui est VRAIMENT là.
            let qualite = seance.isIntervalSession
                || seance.zone.contains("3") || seance.zone.contains("4")
            return qualite ? .allegeeQualite : .allegeeSouple
        case .caVa, .pleineForme:
            return allegementDuJour?.raison == RituelDuMatin.raisonDuCoupDeMou ? .retablie : .inchangee
        }
    }
}

// MARK: - Répondre depuis la notification

/// Le rappel de séance porte les trois réponses : un appui long sur la notification, et l'on
/// répond sans chercher l'app. La réponse ouvre l'app (`.foreground`) : c'est là que la séance
/// change sous les yeux, et c'est là seulement que l'état du programme est chargé.
///
/// La réponse traverse un petit relais sur l'appareil plutôt qu'un appel direct : l'action peut
/// LANCER l'app, et elle arrive alors avant que l'accueil ne soit là pour l'écouter. Le relais la
/// garde jusqu'à ce que l'app la lise, et ne la rend qu'une fois, le jour même.
extension RituelDuMatin {
    static let categorieDeNotification = "haizo.forme-du-matin"
    static let cleEnAttente = "haizo.formeDuMatin.enAttente"

    static func identifiantDAction(_ forme: FormeDuMatin) -> String { "haizo.forme.\(forme.rawValue)" }

    static func forme(dAction identifiant: String) -> FormeDuMatin? {
        FormeDuMatin.allCases.first { identifiantDAction($0) == identifiant }
    }

    static func mettreEnAttente(_ forme: FormeDuMatin, maintenant: Date = .now,
                                defaults: UserDefaults = .standard) {
        defaults.set(["forme": forme.rawValue, "le": maintenant] as [String: Any], forKey: cleEnAttente)
    }

    /// La réponse en attente, retirée du relais. Rien si elle date d'un autre jour : la réponse
    /// d'hier ne dit rien de la forme d'aujourd'hui.
    static func prendreEnAttente(maintenant: Date = .now, defaults: UserDefaults = .standard,
                                 calendrier: Calendar = .current) -> FormeDuMatin? {
        guard let relais = defaults.dictionary(forKey: cleEnAttente) else { return nil }
        defaults.removeObject(forKey: cleEnAttente)
        guard let brut = relais["forme"] as? String, let forme = FormeDuMatin(rawValue: brut),
              let le = relais["le"] as? Date, calendrier.isDate(le, inSameDayAs: maintenant)
        else { return nil }
        return forme
    }
}
