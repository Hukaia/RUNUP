import Foundation
import WatchConnectivity
import Observation

/// The watch's half of the phone↔watch bridge. Two flows:
/// - Inbound: the phone pushes today's session (title, target pace, duration) via
///   `updateApplicationContext` — latest-state semantics, survives the phone being unreachable,
///   exactly what "what's my session today?" needs (no queue of stale sessions).
/// - Outbound: a finished run goes up via `transferUserInfo` — queued delivery, so a run ended
///   in airplane mode / far from the phone still arrives once they reconnect. The phone side
///   (`WatchSessionService`) dedupes on `clientId`, so a retried transfer can't double-insert.
///
/// `@MainActor` : les trois propriétés ci-dessous sont lues par l'écran d'accueil de la montre.
/// Elles étaient écrites depuis les callbacks `WCSessionDelegate`, qui arrivent sur une file
/// système — d'où les `nonisolated` en bas et le décodage du contexte AVANT de traverser.
@MainActor
@Observable
final class WatchConnectivityManager: NSObject {
    static let shared = WatchConnectivityManager()

    /// La séance poussée par le téléphone, le jour qu'elle décrit, et celle du lendemain.
    ///
    /// LE JOUR COMPTE (chantier 8 du check-up). La montre affichait la dernière séance reçue,
    /// sans savoir de quel jour : après minuit, tant que l'app iPhone restait fermée, elle
    /// proposait la séance d'HIER. Le téléphone envoie maintenant le jour et le lendemain, et
    /// `seanceDuJour` choisit selon l'heure qu'il est (`JourPublie`, la même règle que le widget).
    /// Sans jour (un téléphone pas encore à jour), on garde l'ancien comportement.
    private var publiee: SeancePubliee?
    private var jourPublie: Date?
    private var demain: SeancePubliee?

    private var seanceDuJour: SeancePubliee? {
        guard let jourPublie else { return publiee }
        switch JourPublie.ecart(publieLe: jourPublie, maintenant: .now) {
        case 0: return publiee
        case 1: return demain
        default: return nil
        }
    }

    /// Today's session — nil until the first sync (fresh install, phone app not opened since the
    /// watch app was installed), on a rest day, or when what was pushed is too old to trust.
    var sessionTitle: String? { seanceDuJour?.title }
    var sessionPace: String? { seanceDuJour?.pace }
    var sessionDurationMinutes: Int? { seanceDuJour?.durationMinutes }
    /// Jamais affiché : la montre ne fait que le transporter, du téléphone vers le téléphone, pour
    /// que la course revienne en sachant quelle séance elle exécutait.
    var sessionKind: String? { seanceDuJour?.kind }

    /// La disposition de l'écran de course, choisie sur le téléphone. Le défaut tant que rien
    /// n'est arrivé — une montre à jour dont l'app iPhone n'a pas été rouverte doit afficher un
    /// écran cohérent, pas un écran vide.
    private(set) var runLayout: WatchRunLayout = .standard

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Called once from the app's init so the session activates at launch (the lazy `shared`
    /// would otherwise only spin up on first use).
    func activate() {}

    func sendCompletedRun(startedAt: Date, elapsedSeconds: Double, distanceKm: Double, kcal: Double, avgHeartRate: Int) {
        guard WCSession.isSupported() else { return }
        var payload: [String: Any] = [
            "kind": "completedRun",
            // Idempotency key — same role as the club API's client_id: a re-queued transfer
            // (or a delegate double-fire) must not become two RunRecords on the phone.
            "clientId": UUID().uuidString,
            // The séance this run was actually run against — what the start screen displayed,
            // not whatever the phone's plan says at delivery time (could be days later).
            //
            // Quand il n'y en a pas, la clé est OMISE plutôt que remplie avec « Course libre » :
            // ce libellé finirait tel quel, en français, dans l'historique d'une utilisatrice
            // anglophone. Le téléphone applique son propre repli traduit à la réception.
            "startedAt": startedAt.timeIntervalSince1970,
            "elapsedSeconds": elapsedSeconds,
            "distanceKm": distanceKm,
            "kcal": kcal,
            "avgHeartRate": avgHeartRate,
        ]
        if let sessionTitle { payload["title"] = sessionTitle }
        if let sessionKind { payload["sessionKind"] = sessionKind }
        WCSession.default.transferUserInfo(payload)
    }

    private func apply(_ context: SessionContext) {
        publiee = context.aujourdhui
        jourPublie = context.jour
        demain = context.demain
        // On GARDE la dernière disposition connue quand la clé est absente, au lieu de retomber
        // sur le défaut. Un contexte poussé par une version du téléphone qui ne l'envoie pas
        // encore ne doit pas défaire un réglage que la coureuse a pris.
        if let layout = context.runLayout { runLayout = layout }
    }
}

// `nonisolated` : WatchConnectivity rappelle depuis sa propre file. Le dictionnaire `[String: Any]`
// qu'elle fournit n'est pas `Sendable`, donc il est décodé ici, sur place, et seul le résultat —
// trois valeurs simples dans une structure immuable — franchit la limite vers l'acteur principal.
extension WatchConnectivityManager: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        // The context the phone pushed while this app wasn't running is available right after
        // activation — read it so a cold launch still shows today's session.
        let context = SessionContext(session.receivedApplicationContext)
        Task { @MainActor in self.apply(context) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let context = SessionContext(applicationContext)
        Task { @MainActor in self.apply(context) }
    }
}

/// La séance du jour telle que le téléphone la pousse, une fois extraite du `[String: Any]`.
///
/// Déclarée au niveau du fichier, et non imbriquée dans la classe : un type imbriqué dans une
/// classe `@MainActor` en hérite l'isolation, ce qui rendrait son `init` inappelable depuis les
/// callbacks `nonisolated` ci-dessus, qui sont précisément là où il sert.
private struct SessionContext: Sendable {
    var aujourdhui: SeancePubliee?
    var jour: Date?
    var demain: SeancePubliee?
    var runLayout: WatchRunLayout?

    init(_ context: [String: Any]) {
        aujourdhui = SeancePubliee(context, prefixe: "session")
        jour = (context["sessionDay"] as? Double).map(Date.init(timeIntervalSince1970:))
        demain = SeancePubliee(context, prefixe: "tomorrow")
        runLayout = (context["runLayout"] as? String).flatMap(WatchRunLayout.init(wireValue:))
    }
}

/// Une séance telle que le téléphone la pousse : `sessionTitle`, `sessionPace`… pour le jour,
/// `tomorrowTitle`, `tomorrowPace`… pour le lendemain. `nil` sans titre : un jour de repos.
private struct SeancePubliee: Sendable {
    var title: String
    var pace: String?
    var durationMinutes: Int?
    var kind: String?

    init(title: String, pace: String?, durationMinutes: Int?, kind: String?) {
        self.title = title
        self.pace = pace
        self.durationMinutes = durationMinutes
        self.kind = kind
    }

    init?(_ context: [String: Any], prefixe: String) {
        guard let title = context[prefixe + "Title"] as? String else { return nil }
        self.init(title: title, pace: context[prefixe + "Pace"] as? String,
                  durationMinutes: context[prefixe + "DurationMinutes"] as? Int,
                  kind: context[prefixe + "Kind"] as? String)
    }
}

#if DEBUG
extension WatchConnectivityManager {
    /// La séance du jour telle que le téléphone l'enverrait : voir `WatchCaptureSeed`.
    func installerPourCapture(titre: String, allure: String, minutes: Int) {
        publiee = SeancePubliee(title: titre, pace: allure, durationMinutes: minutes, kind: nil)
        jourPublie = nil
    }
}
#endif
