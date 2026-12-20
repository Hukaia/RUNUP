import Foundation

/// CE QU'UNE SORTIE EMPORTE SUR STRAVA (chantiers Ladder, 20 décembre 2026).
///
/// Le serveur décide du chemin (activité déjà là, fichier GPX, activité manuelle : voir
/// `lib/stravaPartage.js`). Ici, on fabrique ce qu'il reçoit, et la phrase qui dit ce que Strava ne
/// sait pas : la séance du plan, la semaine tenue, le nombre d'encouragements reçus.
///
/// # Ce qui n'y est jamais
///
/// Ni les prénoms de ceux qui ont encouragé, ni la fréquence cardiaque, ni le ressenti, ni la photo
/// (l'API de Strava ne documente aucun
/// envoi de photo), ni des heures inventées : le GPX ne part que si chaque point porte la sienne
/// (`GPXExporter.porteSesHeures`), sinon c'est une activité manuelle, durée et distance.
enum StravaPartage {
    /// Le temps laissé à Strava pour traiter un fichier avant de le suivre une seconde fois.
    static let attenteDuSuivi: Duration = .seconds(20)

    /// Le texte que Strava affiche sous la sortie. Dans la langue de l'appareil : c'est la personne
    /// qui l'envoie qui le lira d'abord.
    static func description(titre: String, seanceDuPlan: Bool, semainesTenues: Int,
                            semaineTenue: Bool, encouragements: [String]) -> String {
        var lignes: [String] = [seanceDuPlan
            ? String(localized: "Séance du plan Haizo : \(titre)")
            : String(localized: "Sortie enregistrée avec Haizo")]
        if semaineTenue {
            lignes.append(semainesTenues >= SeancesFaites.serieAnnoncee
                ? String(localized: "Semaine tenue, \(semainesTenues) d'affilée")
                : String(localized: "Semaine tenue"))
        }
        // LE NOMBRE, PAS LES PRÉNOMS : ceux qui ont encouragé sont d'autres utilisateurs de Haizo,
        // et une activité Strava est souvent publique. Leurs prénoms restent dans l'app.
        if !encouragements.isEmpty {
            lignes.append(String(localized: "Encouragements reçus en courant : \(encouragements.count)"))
        }
        return lignes.joined(separator: "\n")
    }

    /// Le sport au sens de Strava (`sport_type`).
    static func sport(_ discipline: Discipline) -> String {
        switch discipline {
        case .run: return "Run"
        case .trail: return "TrailRun"
        case .bike: return "Ride"
        case .swim: return "Swim"
        }
    }

    /// Un identifiant stable par sortie : renvoyer la même ne crée pas deux activités (Strava les
    /// rapproche, et le serveur complète alors l'existante).
    static func idExterne(_ run: RunRecord) -> String {
        "haizo-\(Int(run.date.timeIntervalSince1970))"
    }

    /// « 2026-12-20T10:15:00 » : l'heure de départ telle que l'horloge de l'appareil l'affichait,
    /// sans fuseau. C'est ce que Strava attend pour une activité manuelle (`start_date_local`).
    static func heureLocale(_ date: Date, fuseau: TimeZone = .current) -> String {
        let formateur = DateFormatter()
        formateur.locale = Locale(identifier: "en_US_POSIX")
        formateur.timeZone = fuseau
        formateur.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formateur.string(from: date)
    }

    /// Le corps de l'envoi (voir `sortieValide` dans `lib/stravaPartage.js`).
    static func envoi(_ run: RunRecord, description: String, fuseau: TimeZone = .current) -> [String: Any] {
        var corps: [String: Any] = [
            "nom": run.titreAffiche,
            "description": description,
            "sport": sport(run.discipline),
            "debut": ISO8601DateFormatter().string(from: run.date),
            "debutLocal": heureLocale(run.date, fuseau: fuseau),
            "dureeSecondes": max(1, run.durationSeconds),
            "distanceMetres": Int((run.distanceKm * 1000).rounded()),
            "idExterne": idExterne(run),
        ]
        if GPXExporter.porteSesHeures(run) { corps["gpx"] = GPXExporter.build(run: run) }
        return corps
    }

    /// Faut-il l'envoyer toute seule, à la validation ? Le réglage allumé, une vraie durée, et pas
    /// une sortie qui VIENT de Strava (importée) ou qui y est déjà partie.
    static func doitPartirSeule(_ run: RunRecord, reglage: Bool, connexion: EtatStrava?) -> Bool {
        guard reglage, let connexion, connexion.connecte, connexion.peutEnvoyer else { return false }
        return run.stravaActivityId == nil && run.stravaEnvoyeeId == nil && run.durationSeconds > 0
    }

    /// « View on Strava » : le lien vers l'activité, avec le texte que Strava impose.
    static func lien(_ activiteId: Int) -> URL? {
        URL(string: "https://www.strava.com/activities/\(activiteId)")
    }
}
