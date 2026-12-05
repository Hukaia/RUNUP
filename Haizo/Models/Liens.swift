import Foundation

/// Les pages publiées de Haizo, déclarées une fois.
///
/// # NEUF COPIES, ET UN RENOMMAGE QUI LES A TOUTES CASSÉES
///
/// L'adresse de la politique de confidentialité était écrite en dur à neuf endroits : la fiche App
/// Store dans ses trois langues, le script qui l'envoie à Apple, la page d'assistance, la page de
/// club, le paywall de l'app. Le dépôt a changé de propriétaire, GitHub Pages a suivi — et les neuf
/// copies pointaient toujours vers l'ancien domaine, qui répond 404.
///
/// Conséquences, aucune bruyante : la fiche App Store annonçait une politique de confidentialité
/// introuvable, ce qu'Apple exige de fournir ; et le lien du paywall, dans l'app livrée, ouvrait
/// une page d'erreur au moment précis où quelqu'un s'apprête à payer.
///
/// Un renommage est maintenant UNE ligne ici, plus une dans `ci_scripts/liens.py`, et
/// `check_liens.py` exige que tous les porteurs s'accordent — y compris le HTML et le Markdown, qui
/// ne peuvent pas importer une constante mais peuvent être relus.
enum Liens {
    /// La racine des pages publiées. Elle suit le PROPRIÉTAIRE du dépôt, pas son nom : un
    /// changement de compte la déplace, et c'est exactement ce qui est arrivé.
    static let base = "https://hukaia.github.io/RUNUP"

    static let confidentialite = URL(string: "\(base)/privacy.html")!
    static let assistance = URL(string: "\(base)/support.html")!

    /// L'adresse où l'on écrit à Haizo : « Nous écrire » dans les Réglages, « Un problème avec le
    /// club ». C'était une adresse personnelle, écrite en dur à deux endroits.
    static let adresseDeContact = "contact@hukaia.com"
    static let courrielDeContact = URL(string: "mailto:\(adresseDeContact)")!

    /// La page d'Apple où l'on gère, donc où l'on résilie, un abonnement.
    static let abonnements = URL(string: "https://apps.apple.com/account/subscriptions")!

    /// La fiche App Store de Haizo : le même identifiant que `public/club.html`.
    static let appStore = URL(string: "https://apps.apple.com/app/id6790719663")!

    /// Ce qu'on partage pour faire entrer quelqu'un dans SON club : le lien du club, que l'app
    /// ouvre quand elle est installée et que la page web accueille sinon (`public/club.html`).
    /// Déclaré une fois : la carte « seule dans son club » et le bouton « Inviter » du fil disent
    /// la même chose.
    static func invitationAuClub(nom: String, id: String) -> String {
        String(localized: "Rejoins mon club \(nom) sur Haizo : https://runup-nu.vercel.app/club/\(id)")
    }

    // MARK: - Le partage qui ramène (chantier 10 du check-up)

    /// Le domaine qui sert les pages publiques (`public/` sur Vercel). Il porte encore l'ancien
    /// nom : c'est le seul qui réponde tant qu'un domaine au nom de Haizo n'est pas choisi. Le
    /// changer est cette ligne, plus `applinks:` dans `project.yml`.
    static let domaine = "runup-nu.vercel.app"

    /// Le numéro de fournisseur d'App Store Connect (Analytics > Campagnes), sans lequel Apple
    /// n'attribue aucune installation à une campagne. `nil` tant qu'il n'est pas connu : un
    /// paramètre inventé ne compterait rien. Même valeur que `FOURNISSEUR` dans `public/u.html`
    /// et `public/s.html`.
    static let fournisseurDeCampagne: String? = nil

    /// La fiche App Store, avec le nom de la campagne quand le fournisseur est connu : « affiche »,
    /// « bilan », « badge », « invitation ».
    static func appStore(campagne: String) -> URL {
        guard let fournisseur = fournisseurDeCampagne else { return appStore }
        return URL(string: "https://apps.apple.com/app/apple-store/id6790719663?pt=\(fournisseur)&ct=\(campagne)&mt=8") ?? appStore
    }

    /// L'INVITATION QUI RELIE (chantier 10). Avec un compte, elle mène à `/u/<id>` : la page web
    /// dit qui invite, et sur un iPhone où l'app est installée, le lien ouvre son profil avec
    /// « Suivre ». Sans compte, il n'y a personne à suivre : la fiche App Store.
    ///
    /// Le lien d'avant était la fiche App Store nue : l'invité n'était relié à personne, et
    /// retombait dans un fil vide.
    static func invitation(userId: String?) -> String {
        guard let userId, !userId.isEmpty else {
            return String(localized: "Rejoins-moi sur Haizo, mon appli de coaching running : \(appStore(campagne: "invitation").absoluteString)")
        }
        return String(localized: "Rejoins-moi sur Haizo, mon appli de coaching running : https://\(domaine)/u/\(userId)")
    }

    /// Ce qui accompagne l'affiche d'une sortie. Publiée au club, elle a sa page (`/s/<id>`) : les
    /// chiffres et le prénom, jamais le tracé (voir `lib/partagePublic.js`). Sinon, la fiche App
    /// Store.
    static func sortiePartagee(clientId: UUID?) -> URL {
        guard let clientId else { return appStore(campagne: "affiche") }
        return URL(string: "https://\(domaine)/s/\(clientId.uuidString.lowercased())") ?? appStore(campagne: "affiche")
    }

    /// L'identifiant d'une invitation, lu dans un lien `/u/<id>` (lien universel). `nil` pour tout
    /// autre lien.
    static func invitationDepuis(_ url: URL) -> String? {
        let morceaux = url.pathComponents.filter { $0 != "/" }
        guard url.host == domaine, morceaux.count == 2, morceaux[0] == "u",
              UUID(uuidString: morceaux[1]) != nil else { return nil }
        return morceaux[1].lowercased()
    }
}
