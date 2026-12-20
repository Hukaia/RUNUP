import Foundation

/// Quand envoyer ma semaine à la cohorte de mes courses (chantiers Ladder, 20 décembre 2026).
///
/// À chaque ouverture et après chaque séance faite, mais SEULEMENT quand elle a changé : la même
/// semaine renvoyée dix fois par jour ne dit rien de plus au serveur. La mémoire tient dans une
/// clé, « lundi|prévues|faites ». Une page de course où l'on vient de cocher le partage force
/// l'envoi : la mémoire dirait « déjà envoyée » alors que cette course ne l'a jamais reçue.
enum SemaineALaCohorte {
    static let cleDeMemoire = "cohorte.derniereSemaineEnvoyee"

    static func cle(lundi: Date, prevues: Int, faites: Int) -> String {
        "\(ClubService.jourISO(lundi))|\(prevues)|\(faites)"
    }

    /// Rien à envoyer sans programme en cours ni séance prévue : « 0 sur 0 » n'est pas une semaine.
    static func aEnvoyer(prevues: Int, faites: Int, cle: String, dejaEnvoyee: String?,
                         forcer: Bool, programmeEnCours: Bool) -> Bool {
        guard programmeEnCours, prevues > 0, faites >= 0 else { return false }
        return forcer || cle != dejaEnvoyee
    }
}
