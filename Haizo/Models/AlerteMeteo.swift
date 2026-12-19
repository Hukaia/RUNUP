import Foundation

/// L'ALERTE MÉTÉO DE LA SÉANCE (19 décembre 2026).
///
/// # Ce qu'elle remplace
///
/// Le conseil de pluie ne parlait que dans un cas : de la pluie sur le créneau habituel ET un
/// autre créneau du même jour presque sec. Un jour de pluie continue, il regardait et se taisait ;
/// le froid, le verglas, le vent et la chaleur n'existaient pas pour lui. Charlotte : « je ne
/// reçois pas les notifications de pluie », puis, au choix proposé : une alerte dès qu'il fait
/// mauvais sur la séance, la veille au soir.
///
/// # Ce qu'elle dit, et dans quel ordre
///
/// Une seule alerte par séance, la plus grave : orage, neige ou verglas, pluie, vent fort,
/// chaleur, grand froid. Rien quand il fait beau. La pluie garde le conseil d'avant quand il
/// existe : « ta séance passerait mieux demain midi ».
///
/// # Quand elle part
///
/// La veille à 19 h, PROGRAMMÉE sur le téléphone : elle arrive même si l'app n'est pas rouverte,
/// et sans qu'aucune position ne quitte l'appareil. Si la prévision n'est connue qu'après 19 h,
/// elle part tout de suite, sauf la nuit (22 h à 7 h) où elle attend 7 h ; jamais moins d'une
/// heure avant le créneau, où elle ne servirait plus à rien.
///
/// Tout ici est pur et testé (`AlerteMeteoTests`) : la prévision vient de `RunWeatherService`,
/// l'envoi de `NotificationService`, la mémoire de `WeatherAdviceService`.
enum AlerteMeteo {

    /// Dans l'ordre de gravité : la première qui s'applique est celle qu'on dit.
    enum Nature: String, Codable, CaseIterable, Sendable {
        case orage, neige, pluie, vent, chaleur, froid
    }

    struct Alerte: Equatable, Sendable {
        let nature: Nature
        /// Le jour de la séance.
        let jour: Date
        let creneau: WeatherAdvice.Slot
        /// Pour la pluie seulement : un créneau du même jour nettement plus sec.
        let plusSec: WeatherAdvice.Slot?
        /// Ce que l'alerte chiffre : des degrés (chaleur, froid, neige), des km/h (vent), un
        /// pourcentage (pluie). `nil` pour l'orage.
        let valeur: Int?
    }

    // MARK: Les seuils

    /// 27 °C : au-dessus, une séance d'allure se court plus lentement, et la déshydratation compte.
    static let chaleur = 27.0
    /// -3 °C : le froid qui demande de s'équiper. Zéro aurait alerté chaque matin d'hiver.
    static let grandFroid = -3.0
    /// Un vent moyen de 35 km/h, ou des rafales de 60 : on le sent à chaque kilomètre face au vent.
    static let ventFort = 35.0
    static let rafalesFortes = 60.0
    /// La neige ou le verglas doivent être probables : une heure à 40 %, ou une pluie à 50 % par
    /// moins de zéro.
    static let neigeProbable = 0.4
    static let pluieSousZero = 0.5

    // MARK: La décision

    static func alerte(pour jour: Date, hours: [WeatherAdvice.Hour], creneau: WeatherAdvice.Slot,
                       calendrier: Calendar = .current) -> Alerte? {
        let duCreneau = hours.filter {
            calendrier.isDate($0.date, inSameDayAs: jour)
                && creneau.heures.contains(calendrier.component(.hour, from: $0.date))
        }
        guard !duCreneau.isEmpty else { return nil }
        func alerte(_ nature: Nature, valeur: Int? = nil, plusSec: WeatherAdvice.Slot? = nil) -> Alerte {
            Alerte(nature: nature, jour: jour, creneau: creneau, plusSec: plusSec, valeur: valeur)
        }
        let temperatures = duCreneau.compactMap(\.temperature)

        if duCreneau.contains(where: { $0.phenomene == .orage }) {
            return alerte(.orage)
        }
        let neige = duCreneau.contains {
            ($0.phenomene == .neige && $0.precipitationChance >= neigeProbable)
                || (($0.temperature ?? 1) <= 0 && $0.precipitationChance >= pluieSousZero)
        }
        if neige {
            return alerte(.neige, valeur: temperatures.min().map { Int($0.rounded()) })
        }
        if let pluie = WeatherAdvice.pluie(surLe: creneau, hours, jour: jour, calendrier: calendrier),
           pluie >= WeatherAdvice.pluieProbable {
            // Le conseil de créneau, tel qu'il était : vu depuis minuit, pour que tous les créneaux
            // du jour soient candidats.
            let conseil = WeatherAdvice.advise(hours: hours, usual: creneau,
                                               now: calendrier.startOfDay(for: jour), jour: jour,
                                               calendrier: calendrier)
            return alerte(.pluie, valeur: Int((pluie * 100).rounded()), plusSec: conseil?.prefer)
        }
        let vent = duCreneau.compactMap(\.ventKmh).max() ?? 0
        let rafales = duCreneau.compactMap(\.rafalesKmh).max() ?? 0
        if vent >= ventFort || rafales >= rafalesFortes {
            return alerte(.vent, valeur: Int(max(vent, rafales).rounded()))
        }
        if let chaud = temperatures.max(), chaud >= chaleur {
            return alerte(.chaleur, valeur: Int(chaud.rounded()))
        }
        if let froid = temperatures.min(), froid <= grandFroid {
            return alerte(.froid, valeur: Int(froid.rounded()))
        }
        return nil
    }

    // MARK: Le départ

    /// L'heure de l'alerte de la veille.
    static let heureDeLaVeille = 19
    /// La nuit, rien ne part : de 22 h à 7 h.
    static let finDeJournee = 22
    static let debutDeJournee = 7
    /// Moins d'une heure avant le créneau, l'alerte ne sert plus à rien.
    static let dernierDelai: TimeInterval = 3600
    /// « Tout de suite » : une minute, le temps que la notification se pose.
    static let toutDeSuite: TimeInterval = 60

    static func depart(pour jour: Date, creneau: WeatherAdvice.Slot, maintenant: Date,
                       calendrier: Calendar = .current) -> Date? {
        guard let debutDuCreneau = WeatherAdvice.debut(creneau, jour: jour, calendrier: calendrier) else { return nil }
        let limite = debutDuCreneau.addingTimeInterval(-dernierDelai)
        guard maintenant < limite else { return nil }
        if let veille = calendrier.date(byAdding: .day, value: -1, to: calendrier.startOfDay(for: jour)),
           let soir = calendrier.date(bySettingHour: heureDeLaVeille, minute: 0, second: 0, of: veille),
           soir > maintenant {
            return soir
        }
        let heure = calendrier.component(.hour, from: maintenant)
        if heure >= debutDeJournee && heure < finDeJournee {
            return maintenant.addingTimeInterval(toutDeSuite)
        }
        // La nuit : 7 h, le matin qui suit.
        let jourDuMatin = heure >= finDeJournee
            ? calendrier.date(byAdding: .day, value: 1, to: maintenant) ?? maintenant
            : maintenant
        guard let matin = calendrier.date(bySettingHour: debutDeJournee, minute: 0, second: 0, of: jourDuMatin),
              matin < limite else { return nil }
        return matin
    }

    // MARK: Ce qu'il faut faire, d'après ce qu'on a déjà fait

    /// Ce qu'on a programmé ou envoyé pour un jour. `nature` à `nil` : une levée (« finalement, le
    /// temps s'arrange ») est partie.
    struct Entree: Codable, Equatable, Sendable {
        var nature: Nature?
        var depart: Date
    }

    enum Geste: Equatable {
        /// Programmer (ou reprogrammer) l'alerte du jour à cette heure.
        case programmer(Alerte, Date)
        /// L'alerte est déjà partie, et la prévision a changé de nature : le dire maintenant.
        case changer(Alerte)
        /// L'alerte est déjà partie, et il ne fait plus mauvais : le dire maintenant.
        case lever
        /// Retirer ce qui est programmé et pas encore parti.
        case retirer
        case rien
    }

    static func geste(alerte: Alerte?, jour: Date, creneau: WeatherAdvice.Slot, entree: Entree?,
                      maintenant: Date, calendrier: Calendar = .current) -> Geste {
        let partie = entree.map { $0.depart <= maintenant } ?? false
        if partie, let dite = entree?.nature {
            // Déjà sur l'écran verrouillé : ne la redire que si elle a changé, et avant la séance.
            guard let debut = WeatherAdvice.debut(creneau, jour: jour, calendrier: calendrier),
                  debut > maintenant else { return .rien }
            guard let alerte else { return .lever }
            return alerte.nature == dite ? .rien : .changer(alerte)
        }
        guard let alerte else { return entree == nil || partie ? .rien : .retirer }
        guard let quand = depart(pour: jour, creneau: creneau, maintenant: maintenant,
                                 calendrier: calendrier) else {
            return entree == nil || partie ? .rien : .retirer
        }
        return .programmer(alerte, quand)
    }
}
