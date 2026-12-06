import SwiftUI
import UIKit

/// « SIGNALER UN PROBLÈME » DEPUIS L'ÉCRAN CONCERNÉ (chantier 12 du check-up, 5 décembre 2026).
///
/// Le seul chemin vers nous était au fond des réglages, à quatre gestes de l'accueil, et partait
/// en courriel nu : la version et iOS, rien sur ce qui s'était passé. Un bug en pleine course se
/// signalait tard, sans la donnée qui permettrait de le reproduire, et il est plus simple de
/// laisser un avis d'une étoile que de chercher l'adresse.
///
/// Le message part maintenant de l'écran où le problème s'est vu (la fin de course, une sortie de
/// l'historique, les réglages), avec ce qui aide au diagnostic : la version, le modèle d'appareil,
/// iOS, la langue, et pour une sortie ses chiffres et sa source. JAMAIS son tracé : une position
/// n'aide pas à corriger un bug, et elle dit où l'on habite. La personne voit tout ce qui part
/// avant d'envoyer, dans son app de courriel, et peut l'effacer.
///
/// Sans app de courriel, le message est copié et on dit où le coller, au lieu d'un geste qui ne
/// fait rien.
enum Signalement {
    enum Ecran: String {
        case finDeCourse = "fin de course"
        case sortie = "sortie"
        case reglages = "réglages"
        case club = "club"

        /// Le nom de l'écran dans la mesure (`problem_report_opened`), stable quelle que soit la langue.
        var mesure: String {
            switch self {
            case .finDeCourse: return "end_of_run"
            case .sortie: return "activity"
            case .reglages: return "settings"
            case .club: return "club"
            }
        }
    }

    /// Ce qui a mal tourné pendant une sortie, noté au moment même (voir `AppState.noterUnIncident`).
    /// Il écarte la demande d'avis, et il part dans le signalement, dit tel quel.
    enum Incident: Equatable {
        /// Récupérée au relancement, après une fermeture de l'app en pleine course.
        case recuperee
        /// Courue en position approximative, sans autorisation, ou plus de 30 s sous un signal instable.
        case signalGPSDegrade

        var description: String {
            switch self {
            case .recuperee: return "Récupérée après une fermeture de l'app"
            case .signalGPSDegrade: return "Signal GPS dégradé pendant la course"
            }
        }
    }

    /// Le modèle exact de l'appareil (« iPhone15,2 »), que `UIDevice.model` ne donne pas : il dit
    /// seulement « iPhone ». C'est le modèle qui distingue une puce GPS d'une autre.
    static var modeleDAppareil: String {
        var systeme = utsname()
        uname(&systeme)
        let octets = withUnsafeBytes(of: &systeme.machine) { Array($0.prefix { $0 != 0 }) }
        return String(decoding: octets, as: UTF8.self)
    }

    static func corps(ecran: Ecran, contexte: [String],
                      version: String, build: String, systeme: String,
                      appareil: String, langue: String) -> String {
        let lignes = ["Écran : \(ecran.rawValue)"] + contexte
            + ["Version \(version) (\(build)) · iOS \(systeme) · \(appareil) · \(langue)"]
        return String(localized: "Ce qui s'est passé :\n\n\n---\nCe qui suit aide au diagnostic, tu peux l'effacer :\n")
            + lignes.joined(separator: "\n")
    }

    /// Le corps, avec ce que l'appareil sait de lui-même.
    static func corps(ecran: Ecran, contexte: [String] = []) -> String {
        corps(ecran: ecran, contexte: contexte,
              version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?",
              build: Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?",
              systeme: UIDevice.current.systemVersion,
              appareil: modeleDAppareil,
              langue: Locale.current.identifier)
    }

    static func lien(ecran: Ecran, corps: String) -> URL? {
        var composants = URLComponents(string: Liens.courrielDeContact.absoluteString)
        composants?.queryItems = [
            URLQueryItem(name: "subject", value: "Haizo · problème · \(ecran.rawValue)"),
            URLQueryItem(name: "body", value: corps),
        ]
        return composants?.url
    }

    /// Ce qu'une sortie dit d'elle-même, sans un seul point de son tracé. En notation fixe (point
    /// décimal, nombres bruts) : ces lignes sont pour nous, pas pour l'écran, et se comparent d'un
    /// message à l'autre.
    static func contexte(de sortie: RunRecord, incident: Incident?) -> [String] {
        let source: String
        if sortie.healthWorkoutID != nil {
            source = "Apple Santé"
        } else if !sortie.route.isEmpty {
            source = "GPS du téléphone (\(sortie.route.count) points)"
        } else {
            source = "sans tracé (montre ou saisie)"
        }
        var lignes = [
            "Sortie du \(sortie.date.formatted(.iso8601))",
            "Discipline \(sortie.discipline.rawValue) · \(String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), sortie.distanceKm)) km · \(sortie.durationSeconds) s",
            "Source : \(source)",
        ]
        if let incident { lignes.append(incident.description) }
        if let publication = sortie.clubClientId { lignes.append("Publication \(publication.uuidString.lowercased())") }
        return lignes
    }

    /// Ouvre le courriel prérempli. Sans app de courriel (ou si iOS refuse le lien), le message est
    /// copié et un toast dit où l'envoyer : un bouton qui ne fait rien serait pire que pas de bouton.
    @MainActor
    static func envoyer(ecran: Ecran, corps: String, avec openURL: OpenURLAction, appState: AppState) {
        let repli = {
            UIPasteboard.general.string = corps
            appState.toast(String(localized: "Aucune app de courriel. Le message est copié, colle-le dans un mail à \(Liens.adresseDeContact)."))
            mesurer(ecran, canal: "copied")
        }
        guard let url = lien(ecran: ecran, corps: corps) else { return repli() }
        openURL(url) { accepte in
            if accepte { mesurer(ecran, canal: "mail") } else { repli() }
        }
    }

    private static func mesurer(_ ecran: Ecran, canal: String) {
        Analytics.shared.track(.signalementOuvert, ["screen": .string(ecran.mesure), "channel": .string(canal)])
    }
}
