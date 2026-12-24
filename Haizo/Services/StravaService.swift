import Foundation
import AuthenticationServices
import UIKit
import Observation

/// Real Strava OAuth connect + activity import, et l'envoi des sorties (voir `api/strava/[action].js`
/// et `lib/stravaPartage.js`) — the app only ever holds the public Client ID; the client secret
/// stays server-side (`lib/strava.js`), so tokens are exchanged/refreshed there, never on-device.
///
/// L'application Strava de Haizo existe depuis le 20 décembre 2026 (Client ID 310218). Le serveur
/// a besoin de `STRAVA_CLIENT_ID` et `STRAVA_CLIENT_SECRET` dans Vercel ; sans eux, la connexion
/// échoue proprement côté serveur (`strava_not_configured`).
///
/// # Une application Strava neuve ne connecte qu'UN compte
///
/// Celui de sa créatrice, puis dix après un bouton du tableau de bord Strava ; au-delà, Strava doit
/// l'examiner (developers.strava.com/docs/rate-limits). D'ici là, la connexion de quelqu'un d'autre
/// est refusée par Strava lui-même : l'app le dit (`StravaServiceError.refuseeParStrava`) au lieu
/// d'afficher une erreur réseau.
@Observable
final class StravaService: NSObject {
    static let clientID = "310218"
    /// L'hôte est l'« Authorization Callback Domain » de l'application Strava ; le schéma `haizo`
    /// est celui que l'app déclare (`CFBundleURLSchemes`), donc celui que la feuille de connexion
    /// sait intercepter. Il valait `runup://strava-callback`, un schéma que l'app ne déclare pas :
    /// la connexion n'aurait jamais pu revenir dans l'app.
    private static let redirectURI = "haizo://runup-nu.vercel.app/strava"
    private static let baseURL = URL(string: "https://runup-nu.vercel.app")!

    private var auth: AuthService
    private var authSession: ASWebAuthenticationSession?

    init(auth: AuthService) {
        self.auth = auth
    }

    var isConfigured: Bool { Self.clientID != "REPLACE_WITH_STRAVA_CLIENT_ID" }

    /// Opens Strava's real authorization page in a system browser sheet, then exchanges the
    /// one-time code it redirects back with for real tokens (stored server-side, see
    /// `api/strava/connect`).
    @MainActor
    func connect() async throws {
        guard isConfigured else { throw StravaServiceError.notConfigured }

        var components = URLComponents(string: "https://www.strava.com/oauth/mobile/authorize")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: Self.clientID),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "approval_prompt", value: "auto"),
            // La lecture (l'import) ET l'écriture (l'envoi). Strava laisse décocher chacune : ce
            // qui a vraiment été accordé revient dans l'adresse de retour, et part au serveur.
            URLQueryItem(name: "scope", value: "read,activity:read_all,activity:write")
        ]

        let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: components.url!, callbackURLScheme: "haizo") { url, error in
                if let url {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(throwing: error ?? StravaServiceError.cancelled)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = true
            authSession = session
            session.start()
        }

        let parametres = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
        // Strava revient avec `error=access_denied` quand la personne refuse. Toute autre erreur
        // vient de Strava lui-même ; la plus probable tant que Haizo n'est pas validée est la limite
        // de comptes (voir l'en-tête de ce fichier), mais la documentation ne dit pas sous quelle
        // forme elle revient : l'erreur garde le code reçu, sans prétendre le comprendre.
        if let erreur = parametres.first(where: { $0.name == "error" })?.value {
            throw erreur == "access_denied" ? StravaServiceError.cancelled : StravaServiceError.refuseeParStrava(erreur)
        }
        guard let code = parametres.first(where: { $0.name == "code" })?.value else {
            throw StravaServiceError.missingCode
        }
        let accorde = parametres.first(where: { $0.name == "scope" })?.value ?? ""

        let _: OkResponse = try await send(path: "api/strava/connect", method: "POST",
                                           body: ["code": code, "scope": accorde])
    }

    func disconnect() async throws {
        let _: OkResponse = try await send(path: "api/strava/disconnect", method: "POST")
    }

    /// Connectée ou non, et autorisée à envoyer des sorties ou non.
    func etat() async throws -> EtatStrava {
        let response: StatusResponse = try await send(path: "api/strava/status", method: "GET")
        return EtatStrava(connecte: response.connected, peutEnvoyer: response.canShare ?? false,
                          ouverte: response.open ?? false)
    }

    func status() async throws -> Bool {
        try await etat().connecte
    }

    /// Envoie une sortie (voir `StravaPartage.envoi`). Rend l'identifiant de l'activité Strava,
    /// ou celui d'un envoi encore en traitement.
    func envoyer(_ envoi: [String: Any]) async throws -> ResultatStrava {
        try await send(path: "api/strava/share", method: "POST", body: envoi)
    }

    func suivre(envoi uploadId: Int, description: String) async throws -> ResultatStrava {
        try await send(path: "api/strava/shareStatus", method: "GET",
                       query: ["uploadId": String(uploadId), "description": description])
    }

    /// Real recent running history from Strava — caller (`ProfileView`) inserts each as a local
    /// `RunRecord`, deduped against `stravaActivityId`s already present locally so re-importing
    /// (to pick up newer Strava activity) is always safe.
    func importActivities() async throws -> [StravaImportedRun] {
        let response: ImportResponse = try await send(path: "api/strava/importActivities", method: "POST")
        return response.items
    }

    // MARK: -

    private func send<T: Decodable>(path: String, method: String, body: [String: Any]? = nil,
                                    query: [String: String]? = nil) async throws -> T {
        // `await` : `AuthService` est isolé sur l'acteur principal (il porte l'état de session
        // observé par l'interface). Cette fonction, elle, est volontairement non isolée pour que
        // la sérialisation et le réseau restent hors du fil principal — seule la lecture du jeton
        // y saute, le temps d'un accès.
        guard let token = await auth.token else { throw StravaServiceError.notSignedIn }
        var url = Self.baseURL.appending(path: path)
        if let query, !query.isEmpty {
            url.append(queryItems: query.map { URLQueryItem(name: $0.key, value: $0.value) })
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = Delais.interactif
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "content-type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw StravaServiceError.network(error)
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let statut = (response as? HTTPURLResponse)?.statusCode ?? -1
            // L'accès d'écriture manque (case décochée chez Strava, ou connexion d'avant l'envoi).
            if statut == 403 { throw StravaServiceError.ecritureNonAccordee }
            throw StravaServiceError.badResponse(statut)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(T.self, from: data)
    }
}

extension StravaService: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first ?? ASPresentationAnchor()
    }
}

struct StravaImportedRun: Decodable {
    var stravaActivityId: Int
    var title: String
    var distanceKm: Double
    var durationSeconds: Int
    var date: Date
    var elevationGainM: Int
    var avgHeartRate: Int
}

struct EtatStrava: Equatable {
    var connecte: Bool
    var peutEnvoyer: Bool
    /// La connexion est-elle proposée à qui n'est pas encore connecté ? Le serveur la ferme tant
    /// que Strava n'a pas validé Haizo (dix comptes au plus) : un examinateur d'Apple qui
    /// toucherait le bouton tomberait sur la page d'erreur de Strava. Voir `connexionOuverte`
    /// dans `api/strava/[action].js`. Un serveur qui ne le dit pas la laisse fermée.
    var ouverte: Bool = false

    /// Faut-il montrer Strava dans les Réglages ? Toujours à qui est connecté : il doit pouvoir
    /// régler l'envoi et se déconnecter. Aux autres, seulement quand la connexion est ouverte.
    var aMontrer: Bool { connecte || ouverte }
}

/// Ce que rend un envoi : une activité (`activiteId`), ou un envoi encore en traitement chez Strava
/// (`uploadId`, à suivre plus tard). `mode` : « gps », « manuelle », « completee » (la sortie était
/// déjà sur Strava, sa description a été complétée) ou « enCours ».
struct ResultatStrava: Decodable, Equatable {
    var activiteId: Int?
    var uploadId: Int?
    var mode: String
}

enum StravaServiceError: Error {
    case notConfigured
    /// Strava a refusé la connexion, avec ce code (autre chose qu'un refus de la personne).
    case refuseeParStrava(String)
    case ecritureNonAccordee
    case notSignedIn
    case cancelled
    case missingCode
    case network(Error)
    case badResponse(Int)
}

private struct OkResponse: Decodable { var ok: Bool }
private struct StatusResponse: Decodable { var connected: Bool; var canShare: Bool?; var open: Bool? }
private struct ImportResponse: Decodable { var items: [StravaImportedRun] }
