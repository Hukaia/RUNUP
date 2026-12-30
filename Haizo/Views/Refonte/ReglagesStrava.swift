import SwiftUI

/// STRAVA, DANS LES RÉGLAGES (20 décembre 2026) : se connecter avec le bouton officiel, puis choisir
/// d'y envoyer ses sorties. Le bouton est l'image fournie par Strava (`BoutonStravaConnexion`), comme
/// ses règles de marque l'exigent ; il ouvre leur page d'autorisation.
///
/// Dans les Réglages, sous « Sources de données », et plus dans « Plus de réglages » : c'est là qu'on
/// cherche ce qui relie Haizo à d'autres services (Charlotte : « trop loin dans les réglages »).
/// Seulement avec un compte : la connexion vit sur le serveur. Et seulement quand
/// `EtatStrava.aMontrer` : tant que Strava n'a pas validé Haizo, la section n'existe que pour qui
/// est déjà connecté (21 décembre 2026). C'est `SettingsView` qui en décide, et qui charge l'état.
struct ReglagesStrava: View {
    @Environment(AppState.self) private var appState
    private var profile: UserProfile { appState.profile }
    /// La connexion à Strava en cours (la feuille de Strava est ouverte, ou le serveur répond).
    @State private var stravaEnCours = false

    var body: some View {
        HZGroupeDeReglages(titre: String(localized: "Strava")) {
            if let etat = appState.etatStrava, etat.connecte {
                if etat.peutEnvoyer {
                    HZLigneDeReglage(titre: String(localized: "Envoyer mes sorties sur Strava"),
                                      precision: String(localized: "Chaque sortie validée part sur ton compte Strava, avec la séance du plan, ta semaine tenue et le nombre d'encouragements reçus. Si ta montre l'y a déjà mise, Haizo complète seulement sa description.")) {
                        interrupteur(Binding(get: { profile.envoyerSurStrava }, set: { profile.envoyerSurStrava = $0 }))
                            .accessibilityLabel("Envoyer mes sorties sur Strava")
                    }
                } else {
                    // Le bouton officiel SOUS le texte : à 237 points de large, il écrasait la phrase
                    // à côté de lui dans une ligne.
                    invitation(String(localized: "Strava est connecté en lecture seule. Reconnecte-le en laissant cochée l'autorisation d'envoyer des activités."))
                }
                HZLigneDeReglage(titre: String(localized: "Se déconnecter de Strava"), filet: false) {
                    Button(String(localized: "Déconnecter")) { Task { await deconnecterStrava() } }
                        .hzTexte(.c15, .semi)
                        .foregroundStyle(HZCouleur.encre)
                        .disabled(stravaEnCours)
                }
            } else {
                invitation(String(localized: "Envoie tes sorties sur ton compte Strava, avec ce que Haizo sait d'elles."))
            }
            // « COMPATIBLE WITH STRAVA », le logo officiel tel quel (noir, blanc en thème sombre) : la
            // seule façon que les règles de marque de Strava permettent de dire que Haizo fonctionne
            // avec lui. Plus petit que tout ce qui l'entoure, et jamais près du nom de Haizo.
            Image("CompatibleAvecStrava")
                .resizable()
                .scaledToFit()
                .frame(height: HZReglages.hauteurDuLogoStrava)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, HZReglages.margeDUneLigneALaPrecision)
                .accessibilityLabel("Compatible with Strava")
        }
    }

    /// Une phrase, et le bouton officiel dessous.
    private func invitation(_ texte: String) -> some View {
        VStack(alignment: .leading, spacing: HZEspace.entrePilules) {
            Text(texte)
                .hzParagraphe(.c13, .medium, interligne: HZReglages.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
            boutonStrava
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, HZReglages.margeDUneLigneALaPrecision)
    }

    private var boutonStrava: some View {
        Button { Task { await connecterStrava() } } label: {
            Image("BoutonStravaConnexion")
                .resizable()
                .scaledToFit()
                .frame(height: HZReglages.hauteurDuBoutonStrava)
        }
        .buttonStyle(.plain)
        .disabled(stravaEnCours)
        .opacity(stravaEnCours ? HZReglages.opaciteEnCours : HZReglages.opacitePleine)
        .accessibilityLabel("Connect with Strava")
    }

    private func connecterStrava() async {
        stravaEnCours = true
        defer { stravaEnCours = false }
        do {
            try await StravaService(auth: appState.auth).connect()
            await appState.rafraichirStrava()
            if appState.etatStrava?.peutEnvoyer == true { profile.envoyerSurStrava = true }
        } catch StravaServiceError.cancelled {
            return
        } catch StravaServiceError.refuseeParStrava {
            appState.toast(String(localized: "Strava a refusé la connexion. Tant que Strava n'a pas validé Haizo, seuls quelques comptes peuvent s'y connecter."))
        } catch {
            appState.toast(String(localized: "Connexion à Strava impossible : \(PanneReseau.motif(pour: error))."))
        }
    }

    private func deconnecterStrava() async {
        stravaEnCours = true
        defer { stravaEnCours = false }
        do {
            try await StravaService(auth: appState.auth).disconnect()
            profile.envoyerSurStrava = false
            // La connexion reste proposée telle que le serveur l'a dit : se déconnecter quand elle
            // est fermée fait disparaître la section, ce qui est juste (rien à y faire).
            appState.etatStrava = EtatStrava(connecte: false, peutEnvoyer: false,
                                             ouverte: appState.etatStrava?.ouverte ?? false)
        } catch {
            appState.toast(String(localized: "Déconnexion de Strava impossible : \(PanneReseau.motif(pour: error))."))
        }
    }

    private func interrupteur(_ valeur: Binding<Bool>) -> some View {
        Toggle("", isOn: valeur)
            .labelsHidden()
            .toggleStyle(HZStyleDInterrupteur())
    }
}
