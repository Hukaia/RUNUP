import UIKit

/// Thin wrapper over UIKit's feedback generators. Before this, the app had zero haptic feedback
/// anywhere — `HZStyleDAppui` gives every tap a visual press-down, but nothing physical backed
/// the moments that actually matter (finishing a run, a streak milestone, a kudos tap), which is
/// exactly the kind of gap that makes an app feel like a prototype next to Strava/Nike Run Club.
enum Haptics {
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    /// The correct generator for picker/tab/segmented-style selection changes — lighter and more
    /// appropriate than `.impact` for "you moved to a different option," not "something happened."
    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    // MARK: - Le langage de la course (deuxième passe, 14 décembre 2026)
    //
    // Chaque moment de la course a sa vibration, et elle veut toujours dire la même chose : c'est
    // ce qui permet de savoir, téléphone dans la poche, ce qui vient de se passer. Avant, le
    // kilomètre et chaque changement de phase donnaient le même coup moyen.

    /// Un kilomètre bouclé : deux petits coups.
    static func kilometre() {
        let generateur = UIImpactFeedbackGenerator(style: .light)
        generateur.prepare()
        generateur.impactOccurred()
        DispatchQueue.main.asyncAfter(deadline: .now() + ecartDesDeuxCoups) {
            generateur.impactOccurred()
        }
    }

    /// Le début d'un effort : un coup franc.
    static func debutDEffort() { impact(.heavy) }

    /// Le début d'une récupération : un coup doux.
    static func debutDeRecuperation() { impact(.soft) }

    /// L'écart entre les deux coups du kilomètre : assez pour qu'on en sente deux, pas assez pour
    /// qu'on les prenne pour deux événements.
    static let ecartDesDeuxCoups: TimeInterval = 0.14
}
