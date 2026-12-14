import SwiftUI

/// LE MOUVEMENT DE L'APP : QUELQUES RÉGLAGES, PAS UNE COLLECTION.
///
/// Il a remplacé le mouvement de l'ancien système. Chaque réglage garde la raison qu'il avait :
///
///   • `ecran`   — le changement d'écran. 0,22 s d'`easeOut` : assez court pour ne pas se faire
///                 attendre, assez long pour que le fond vide des deux écrans croisés se couvre.
///   • `chiffre` — un chiffre qui change (chrono, allure). 0,18 s : sous les 200 ms au-delà
///                 desquelles un chrono se met à trembler au lieu de défiler.
///   • `ressort` — ce qui arrive à l'écran et se pose (une carte, une pastille).
///   • `glisse`  — une valeur qui se parcourt (une barre qui avance), sans rebond : elle ne remplace
///                 rien, elle montre une quantité qui se remplit.
///   • `trace`   — un tracé qui se dessine. Plus long, parce que ce n'est pas une transition : il doit
///                 seulement être fini avant qu'on ait besoin de le lire.
///   • `choix`   — le cadran de discipline qui s'ouvre sous le doigt, avec un léger rebond.
///
/// « Réduire les animations » ne veut pas dire des animations plus courtes : la valeur doit SAUTER.
/// C'est `respecter`.
enum HZMouvement {
    static let ecran = Animation.easeOut(duration: 0.22)
    static let chiffre = Animation.easeOut(duration: 0.18)
    static let ressort = Animation.spring(duration: 0.28, bounce: 0.12)
    static let glisse = Animation.spring(duration: 0.50, bounce: 0)
    static let trace = Animation.timingCurve(0.22, 0.61, 0.36, 1, duration: 0.70)
    static let choix = Animation.spring(duration: 0.26, bounce: 0.26)

    /// De combien une page ouverte depuis une autre se décale en entrant : petit, parce que
    /// translater une page entière oblige le système à composer deux calques plein cadre pendant
    /// qu'il construit déjà l'écran qui arrive.
    static let decalageDePage: CGFloat = 28

    /// La même animation, ou AUCUNE si la personne a demandé moins de mouvement.
    static func respecter(_ reduireLeMouvement: Bool, _ animation: Animation) -> Animation? {
        reduireLeMouvement ? nil : animation
    }
}

extension AppScreen {
    /// La transition de CET écran. Chaque écran emporte la sienne : une page ouverte depuis une
    /// autre entre par la droite et sort par la droite, la racine d'un onglet ne bouge pas — elle
    /// se fond. Rien ne se croise, parce qu'un seul des deux écrans se déplace.
    var transitionDecran: AnyTransition {
        // UN ONGLET SE FOND, ET RIEN D'AUTRE. Il passait en plus par une échelle de 0,98 : pendant
        // qu'une vue est mise à l'échelle, SwiftUI ne la laisse plus déborder sous la barre d'état,
        // donc l'écran entrait soixante points trop bas, une bande blanche au-dessus de son en-tête,
        // puis remontait d'un coup à la fin de l'animation. C'est le « sursaut » que Charlotte a
        // filmé (23 novembre). Un fondu ne déplace rien, donc rien ne peut sauter.
        guard !estRacineDOnglet else { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: HZMouvement.decalageDePage)),
            removal: .opacity.combined(with: .offset(x: HZMouvement.decalageDePage))
        )
    }
}

// MARK: - Les moments (chantier « plus stylée », 14 décembre 2026)
//
// L'app se fondait d'un écran à l'autre, et c'était tout : un premier 10 km, un record, un défi
// relevé passaient comme n'importe quelle valeur. La maquette validée par Charlotte ajoute deux
// gestes, et seulement deux : les très grands chiffres défilent jusqu'à leur valeur, et un moment
// qui compte est fêté par un aplat noir qui balaie l'écran avec son titre en rose géant.

extension HZMouvement {
    /// Un grand chiffre qui défile jusqu'à sa valeur : assez long pour qu'on le voie monter, assez
    /// court pour ne pas faire attendre la lecture.
    static let defilement = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.85)
    /// L'aplat de la fête qui entre ou qui sort.
    static let balayage = Animation.timingCurve(0.6, 0, 0.2, 1, duration: 0.42)
    /// Combien de temps le titre de la fête reste plein écran.
    static let tenueDeLaFete: Duration = .milliseconds(1100)
    /// L'écart entre deux segments du défi qui se remplissent.
    static let ecartDesSegments: Duration = .milliseconds(110)
}

/// UN TRÈS GRAND CHIFFRE QUI DÉFILE de zéro à sa valeur quand il apparaît, puis d'une valeur à la
/// suivante quand elle change (la période de Stats). Les styles (`hzAffichage`, `hzVedette`)
/// s'appliquent dessus comme sur un `Text`. VoiceOver lit la valeur finale, jamais les étapes ; et
/// si le téléphone demande moins de mouvement, la valeur s'affiche d'un coup.
struct HZNombreQuiDefile: View {
    let cible: Double
    let ecrire: (Double) -> String

    @Environment(\.accessibilityReduceMotion) private var reduireLeMouvement
    @State private var affichee: Double?

    var body: some View {
        HZNombreAnime(valeur: affichee ?? cible, ecrire: ecrire)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ecrire(cible))
            .task {
                guard affichee == nil, !reduireLeMouvement, cible > 0 else { return }
                affichee = 0
                // Un temps de rendu à zéro, sans quoi les deux changements tombent dans la même
                // transaction et rien ne défile.
                try? await Task.sleep(for: .milliseconds(40))
                withAnimation(HZMouvement.defilement) { affichee = cible }
            }
            .onChange(of: cible) { _, nouvelle in
                withAnimation(HZMouvement.respecter(reduireLeMouvement, HZMouvement.defilement)) { affichee = nouvelle }
            }
    }
}

/// Le texte d'un nombre que SwiftUI sait interpoler : `animatableData` est la valeur elle-même.
private struct HZNombreAnime: View, Animatable {
    var valeur: Double
    let ecrire: (Double) -> String

    var animatableData: Double {
        get { valeur }
        set { valeur = newValue }
    }

    var body: some View {
        Text(verbatim: ecrire(valeur))
    }
}

/// LA FÊTE D'UN MOMENT : un aplat noir balaie l'écran de gauche à droite avec le titre en rose
/// géant, tient un instant, puis repart vers la droite et laisse voir l'écran. Elle ne bloque aucun
/// geste (le toucher passe au travers), dure moins de deux secondes, et ne s'affiche pas quand le
/// téléphone demande moins de mouvement : la vibration suffit alors.
struct HZFete: View {
    let titre: String
    let sousTitre: String?
    /// Appelé quand l'aplat est reparti : l'écran retire la fête.
    let finie: () -> Void

    @State private var entree = false
    @State private var sortie = false

    var body: some View {
        ZStack(alignment: .leading) {
            HZCouleur.noir
            VStack(alignment: .leading, spacing: HZEspace.sousUnTitre) {
                Text(titre)
                    .hzAffichage(.heros)
                    .hzVedette()
                    .minimumScaleFactor(HZFete.reductionDuTitre)
                    .fixedSize(horizontal: false, vertical: true)
                if let sousTitre {
                    Text(sousTitre)
                        .hzTexte(.c17, .gras)
                        .foregroundStyle(HZCouleur.blanc)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, HZEspace.marge)
        }
        .mask {
            GeometryReader { cadre in
                Rectangle()
                    .offset(x: sortie ? cadre.size.width : (entree ? 0 : -cadre.size.width))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .task {
            withAnimation(HZMouvement.balayage) { entree = true }
            try? await Task.sleep(for: HZMouvement.tenueDeLaFete)
            withAnimation(HZMouvement.balayage) { sortie = true }
            try? await Task.sleep(for: .milliseconds(450))
            finie()
        }
    }

    /// Un titre long (« Premier marathon ») se réduit plutôt que de déborder.
    static let reductionDuTitre: CGFloat = 0.5
}
