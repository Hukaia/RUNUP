import SwiftUI

/// LA QUESTION DES STATISTIQUES D'USAGE : ses mots, en un seul endroit.
///
/// # POURQUOI ELLE REVIENT (5 décembre 2026, chantier 1 du check-up)
///
/// `Analytics` n'envoie rien avant un « oui » explicite (`Analytics.sendNextBatch`), et c'est
/// juste. Mais depuis la nouvelle inscription de mi-novembre, ce « oui » n'était plus demandé
/// nulle part : il ne restait qu'un interrupteur au fond de Réglages, Plus de réglages. Résultat
/// mesuré dans le check-up : l'entonnoir d'inscription, la première course, le mur d'abonnement
/// et même le temps de lancement restaient sur les téléphones. Personne ne pouvait dire combien
/// de gens finissent l'inscription.
///
/// La question est donc posée à deux endroits, avec les mêmes mots :
///   • dans l'inscription, juste avant le compte (`OnboardingContainerView`) ;
///   • une seule fois sur l'accueil, pour qui s'est inscrit pendant que la question n'existait
///     pas (`CarteDesStatistiques`).
///
/// # CE QU'ELLE DOIT RESTER
///
/// Refusable d'un geste, sans réponse cochée d'avance, et vraie. Le texte dit ce qui part
/// (les écrans, les étapes, les courses lancées et terminées avec distance et durée arrondies)
/// et ce qui ne part jamais (ce qu'on écrit, la position, Apple Santé) : c'est exactement ce que
/// décrit la politique, section « Statistiques d'usage ».
enum QuestionDesStatistiques {
    static var titre: String { String(localized: "Tu nous aides à améliorer Haizo ?") }

    static var oui: String { String(localized: "Oui, partager les statistiques") }

    static var ceQuiPart: String {
        String(localized: "Les écrans ouverts, les étapes franchies, les courses lancées et terminées, avec distance et durée arrondies. Jamais ce que tu écris, ta position ou tes données Santé.")
    }

    static var non: String { String(localized: "Non merci") }

    static var ceQueDitLeNon: String {
        String(localized: "Rien n'est envoyé. Tu peux changer d'avis dans les Réglages.")
    }
}

/// LA MÊME QUESTION, UNE SEULE FOIS, POUR QUI S'EST INSCRIT SANS L'AVOIR VUE.
///
/// Elle ne paraît que si la question n'a jamais reçu de réponse (`Analytics.Consentement.pasDemande`)
/// et disparaît dès qu'on répond, dans un sens comme dans l'autre. Elle ne paraît jamais sur une
/// capture : une image de l'App Store montre le produit, pas une question de mesure.
struct CarteDesStatistiques: View {
    /// Appelée après la réponse, pour que l'écran qui la porte la retire.
    let aRepondu: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: HZEspace.entreCommandes) {
            HZTitreDeSection(titre: QuestionDesStatistiques.titre)
            Text(QuestionDesStatistiques.ceQuiPart)
                .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
            // L'un sous l'autre : côte à côte, « Oui, partager les statistiques » tient dans la
            // moitié d'un iPhone étroit seulement en rétrécissant, et se coupe en grand texte.
            VStack(spacing: HZEspace.entreTuiles) {
                HZBoutonPilule(libelle: QuestionDesStatistiques.oui, hauteur: .moyenne,
                               fond: HZCouleur.encre, couleur: HZCouleur.blanc, etendu: true) {
                    repondre(.accepte)
                }
                HZBoutonPilule(libelle: QuestionDesStatistiques.non, hauteur: .moyenne,
                               fond: HZCouleur.surfaceClaire, couleur: HZCouleur.encre, etendu: true) {
                    repondre(.refuse)
                }
            }
            Text(QuestionDesStatistiques.ceQueDitLeNon)
                .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, HZEspace.entreSections)
    }

    private func repondre(_ choix: Analytics.Consentement) {
        Analytics.shared.consentir(choix)
        aRepondu()
    }
}
