import AppIntents
import Foundation

/// LE RELAIS DE LA RÉPONSE DU MATIN, entre ce qui la reçoit et l'app qui l'applique.
///
/// Deux portes répondent au rituel sans passer par l'accueil : le rappel de séance (un appui long
/// sur la notification) et le widget de l'écran d'accueil (trois boutons). L'une et l'autre peuvent
/// LANCER l'app, et la réponse arrive alors avant que l'accueil ne soit là pour l'écouter. Le
/// relais la garde, dans le conteneur partagé avec le widget, jusqu'à ce que l'app la lise ; il ne
/// la rend qu'une fois, et seulement le jour même. Voir `RituelDuMatin`.
///
/// La forme voyage en texte brut (`FormeDuMatin.rawValue`) : ce fichier est compilé dans le widget,
/// qui ne voit pas `Haizo/Models`.
enum RelaisDuMatin {
    static let cle = "haizo.formeDuMatin.enAttente"

    /// Le conteneur partagé avec le widget ; celui de l'app à défaut (il existe toujours sur un
    /// appareil réel, l'App Group étant déclaré dans les deux cibles).
    static var defaults: UserDefaults {
        UserDefaults(suiteName: DailyGoalsSnapshot.appGroupID) ?? .standard
    }

    static func mettreEnAttente(_ forme: String, maintenant: Date = .now, defaults: UserDefaults = RelaisDuMatin.defaults) {
        defaults.set(["forme": forme, "le": maintenant] as [String: Any], forKey: cle)
    }

    /// La réponse en attente, retirée du relais. Rien si elle date d'un autre jour.
    static func prendreEnAttente(maintenant: Date = .now, defaults: UserDefaults = RelaisDuMatin.defaults,
                                 calendrier: Calendar = .current) -> String? {
        guard let relais = defaults.dictionary(forKey: cle) else { return nil }
        defaults.removeObject(forKey: cle)
        guard let forme = relais["forme"] as? String, let le = relais["le"] as? Date,
              calendrier.isDate(le, inSameDayAs: maintenant)
        else { return nil }
        return forme
    }
}

extension Notification.Name {
    /// Une réponse du rituel du matin attend dans le relais.
    static let haizoFormeDuMatin = Notification.Name("haizo.forme-du-matin")
}

/// Répondre au rituel du matin depuis le widget. Ouvre l'app (`openAppWhenRun`) : c'est là que la
/// séance change sous les yeux, et là seulement que le programme est chargé.
struct RepondreAuMatinIntent: AppIntent {
    static let title: LocalizedStringResource = "Dire ma forme du jour"
    static let openAppWhenRun = true
    static let isDiscoverable = false

    @Parameter(title: "Forme")
    var forme: String

    init() {
        forme = "caVa"
    }

    init(forme: String) {
        self.forme = forme
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        RelaisDuMatin.mettreEnAttente(forme)
        NotificationCenter.default.post(name: .haizoFormeDuMatin, object: nil)
        return .result()
    }
}
