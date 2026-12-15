import Foundation

/// TA MONTRE (plan des montres, étape 1, 15 décembre 2026). Voir `PLAN_MONTRES.md`.
///
/// Les sorties enregistrées par une Garmin, une COROS, une Suunto ou une Polar arrivent DÉJÀ dans
/// Haizo : l'app de chaque marque sait les écrire dans Apple Santé, et Haizo les y lit, quelle que
/// soit leur source. Personne ne le savait : les réglages ne montraient qu'« Apple Santé ». Ce type
/// dit, pour la montre qu'on a, ce qu'il faut activer — et rien de ce qui ne marche pas encore :
/// envoyer la séance du jour sur une Garmin ou une COROS attend l'accès à leurs programmes
/// partenaires, et n'est pas annoncé avant de fonctionner.
enum MarqueDeMontre: String, CaseIterable, Identifiable, Sendable {
    case appleWatch, garmin, coros, suunto, polar, autre, aucune

    var id: String { rawValue }

    var nom: String {
        switch self {
        case .appleWatch: return "Apple Watch"   // nom de marque
        case .garmin: return "Garmin"            // nom de marque
        case .coros: return "COROS"              // nom de marque
        case .suunto: return "Suunto"            // nom de marque
        case .polar: return "Polar"              // nom de marque
        case .autre: return String(localized: "Une autre montre")
        case .aucune: return String(localized: "Pas de montre")
        }
    }

    /// Ce qu'il faut faire pour que ses sorties arrivent dans Haizo. `santeConnectee` : Apple Santé
    /// est-elle déjà activée dans Haizo — sans elle, rien n'arrive, quelle que soit la montre.
    func consigne(santeConnectee: Bool) -> String {
        let sante = String(localized: "D'abord, active Apple Santé juste au-dessus.")
        switch self {
        case .appleWatch:
            return String(localized: "L'app Haizo de ta montre lance tes séances, et tes sorties arrivent ici d'elles-mêmes.")
        case .garmin:
            let geste = String(localized: "Dans l'app Garmin Connect, ouvre les applications connectées et autorise Apple Santé à recevoir tes activités : tes sorties Garmin arriveront ici.")
            return santeConnectee ? geste : sante + " " + geste
        case .coros:
            let geste = String(localized: "Dans l'app COROS, ouvre les applications tierces et active Apple Santé : tes sorties COROS arriveront ici.")
            return santeConnectee ? geste : sante + " " + geste
        case .suunto:
            let geste = String(localized: "Dans l'app Suunto, ouvre les partenaires et connecte Apple Santé : tes sorties Suunto arriveront ici.")
            return santeConnectee ? geste : sante + " " + geste
        case .polar:
            let geste = String(localized: "Dans l'app Polar Flow, active le partage avec Apple Santé : tes sorties Polar arriveront ici.")
            return santeConnectee ? geste : sante + " " + geste
        case .autre:
            let geste = String(localized: "Si l'app de ta montre sait écrire dans Apple Santé, active-le : tes sorties arriveront ici.")
            return santeConnectee ? geste : sante + " " + geste
        case .aucune:
            return String(localized: "Haizo enregistre tes sorties avec le GPS de ton iPhone.")
        }
    }

    /// La valeur envoyée à la mesure (`watch_declared`), dans une liste fermée.
    var mesure: String { rawValue }

    static func depuis(_ brut: String?) -> MarqueDeMontre? {
        brut.flatMap(MarqueDeMontre.init(rawValue:))
    }
}
