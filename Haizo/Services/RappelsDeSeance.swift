import Foundation

/// Quels rappels de séance programmer, et quand. Une fonction pure : `NotificationService` ne fait
/// que l'appliquer.
///
/// # LE DÉFAUT QU'ELLE CORRIGE (3 décembre 2026)
///
/// Il n'y avait qu'UN rappel, pour le jour même à 18 h, reprogrammé à chaque ouverture de l'app.
/// Conséquence : un jour où l'app n'était pas ouverte avant 18 h, il n'y avait pas de rappel du
/// tout. C'est exactement le jour où il servait. Et 18 h pour tout le monde, alors que l'app
/// demande à l'inscription si l'on court le matin, le midi ou le soir.
///
/// Elle programme donc TOUS les jours de séance qui restent dans la semaine, chacun à l'heure du
/// créneau déclaré. Pas au-delà : la semaine suivante n'existe pas encore, elle est construite au
/// changement de semaine d'après la forme de celle qui s'achève. Programmer « une séance » pour
/// lundi prochain serait annoncer un contenu qu'on ne connaît pas.
///
/// Chaque ouverture de l'app recalcule tout : une séance faite, allégée ou déplacée met son rappel
/// à jour, et un jour de repos n'en a jamais.
enum RappelsDeSeance {

    /// Le préfixe des identifiants. Chaque jour a le sien (`….3` pour jeudi), pour pouvoir tout
    /// retirer d'un coup sans toucher aux autres notifications de l'app.
    static let prefixe = "haizo.daily-session-reminder"

    struct Rappel {
        let identifiant: String
        let quand: DateComponents
        let seance: WorkoutSession
    }

    /// L'heure du rappel, d'après `UserProfile.preferredTimeOfDay`. Un peu AVANT le créneau
    /// (`WeatherAdvice.Slot`) : le rappel sert à décider de partir, pas à constater qu'on aurait dû.
    /// Pas avant 7 h, même pour qui court tôt : un rappel n'a pas à réveiller. « Ça varie » et une
    /// réponse absente prennent le soir, comme la météo.
    static func heure(pour preference: String?) -> (heure: Int, minute: Int) {
        switch WeatherAdvice.Slot.from(preference) {
        case .morning: return (7, 0)
        case .noon: return (11, 30)
        case .evening: return (17, 30)
        }
    }

    /// Les rappels de la semaine en cours, du jour même au dimanche, dans l'ordre.
    ///
    /// - `semaine` : `UserProfile.weekSessions` (0 = lundi … 6 = dimanche).
    /// - Un jour est retenu s'il porte une séance d'au moins une minute, qu'elle n'est pas faite,
    ///   et que l'heure du rappel n'est pas déjà passée.
    static func aProgrammer(semaine: [PlannedDay], preference: String?, maintenant: Date,
                            calendrier: Calendar = .current) -> [Rappel] {
        let rangDuJour = (calendrier.component(.weekday, from: maintenant) + 5) % 7
        guard let lundi = calendrier.date(byAdding: .day, value: -rangDuJour,
                                          to: calendrier.startOfDay(for: maintenant)) else { return [] }
        let (h, m) = heure(pour: preference)

        return semaine
            .filter { $0.weekday >= rangDuJour && $0.weekday <= 6 && !$0.completed }
            .sorted { $0.weekday < $1.weekday }
            .compactMap { jour -> Rappel? in
                guard let seance = jour.session, seance.durationMinutes > 0,
                      let date = calendrier.date(byAdding: .day, value: jour.weekday, to: lundi),
                      let moment = calendrier.date(bySettingHour: h, minute: m, second: 0, of: date),
                      moment > maintenant else { return nil }
                let quand = calendrier.dateComponents([.year, .month, .day, .hour, .minute], from: moment)
                return Rappel(identifiant: "\(prefixe).\(jour.weekday)", quand: quand, seance: seance)
            }
    }
}
