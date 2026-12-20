import SwiftUI

/// « EN CE MOMENT » : ceux de mes clubs et ceux que je suis qui courent maintenant, avec un bouton
/// pour les encourager (la course en direct, 19 décembre 2026). En haut de la Communauté.
///
/// Rien quand personne ne court : la rangée n'existe pas, plutôt qu'un « personne ne court »
/// qui occuperait la place du fil. Rien non plus quand le chargement échoue : c'est un bonus au-
/// dessus du fil, pas une page, et une erreur ici ferait croire que le fil lui-même est en panne.
///
/// La liste se relit toutes les trente secondes tant que l'écran est affiché : une sortie dure
/// des dizaines de minutes, et le serveur ne garde une personne « en cours » que trois minutes
/// après son dernier signal.
struct EnCeMomentView: View {
    @Environment(AppState.self) private var appState
    @State private var coureurs: [CoureurEnDirect] = []
    /// Ceux que je viens d'encourager, gardés ici le temps que le serveur le confirme à la
    /// prochaine lecture : le bouton change tout de suite.
    @State private var encourages: Set<String> = []
    @State private var envoiEnCours: String?

    private var clubService: ClubService { ClubService(auth: appState.auth) }

    var body: some View {
        // UNE PILE TOUJOURS PRÉSENTE, VIDE QUAND PERSONNE NE COURT. Un `Group` vide n'aurait
        // aucun enfant où accrocher `.task` : la liste ne se chargerait jamais, et la rangée ne
        // pourrait donc jamais apparaître. Vide, la pile ne mesure rien, et l'écart du dessous
        // n'est posé que lorsqu'il y a quelque chose à séparer du reste.
        VStack(alignment: .leading, spacing: HZEspace.entreTuiles) {
            if !coureurs.isEmpty {
                HZTitreDeSection(titre: String(localized: "En ce moment"))
                ForEach(coureurs) { coureur in
                    ligne(coureur)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, coureurs.isEmpty ? HZEnDirect.sansEcart : HZEspace.entreSections)
        .task {
            while !Task.isCancelled {
                await charger()
                try? await Task.sleep(for: HZEnDirect.relecture)
            }
        }
    }

    private func ligne(_ coureur: CoureurEnDirect) -> some View {
        let dejaFait = coureur.vientDEncourager || encourages.contains(coureur.userId)
        return HStack(spacing: HZEspace.entreTuiles) {
            ZStack(alignment: .bottomTrailing) {
                Text(HZAvatar.initiales(prenom: coureur.nom, nom: nil))
                    .hzTexte(.c14, .gras)
                    .foregroundStyle(HZCouleur.blanc)
                    .frame(width: HZDiametre.commande.rawValue, height: HZDiametre.commande.rawValue)
                    .background(HZCouleur.noir, in: Circle())
                // Le point qui dit « maintenant », comme le point d'un direct.
                // L'accent, pas l'aplat : l'aplat est noir le jour, et le point se perdait sur le
                // disque noir des initiales (captures du build 1796).
                Circle()
                    .fill(HZCouleur.accent)
                    .frame(width: HZEnDirect.point, height: HZEnDirect.point)
                    .overlay(Circle().stroke(HZCouleur.feuille, lineWidth: HZEnDirect.contourDuPoint))
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: HZEnDirect.sousLeNom) {
                Text(verbatim: coureur.nom)
                    .hzTexte(.c15, .gras)
                    .foregroundStyle(HZCouleur.encre)
                    .lineLimit(1)
                Text(detail(coureur))
                    .hzTexte(.c13, .medium)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            HZBoutonPilule(libelle: dejaFait ? String(localized: "Encouragé") : String(localized: "Encourager"),
                           dessin: .coeur,
                           hauteur: .petite,
                           fond: dejaFait ? HZCouleur.surfaceClaire : HZCouleur.aplat,
                           couleur: dejaFait ? HZCouleur.secondaireSurClair : HZCouleur.blanc,
                           cote: HZEnDirect.coteDuCoeur) {
                Task { await encourager(coureur) }
            }
            .disabled(dejaFait || envoiEnCours == coureur.userId)
            .accessibilityLabel(dejaFait ? String(localized: "Encouragement envoyé à \(coureur.nom)")
                                         : String(localized: "Encourager \(coureur.nom)"))
        }
        .accessibilityElement(children: .contain)
    }

    /// « Course · 6,2 km · depuis 34 min ». La distance est celle du dernier signal, à la minute.
    private func detail(_ coureur: CoureurEnDirect) -> String {
        let discipline = Discipline(rawValue: coureur.discipline)?.title ?? Discipline.run.title
        let minutes = max(HZEnDirect.aucuneMinute, Int(Demonstration.maintenant.timeIntervalSince(coureur.depuis) / HZEnDirect.secondesParMinute))
        return [discipline,
                Distances.km(coureur.distanceKm),
                String(localized: "depuis \(minutes) min")].joined(separator: " · ")
    }

    private func charger() async {
        guard appState.auth.isSignedIn else { coureurs = []; return }
        if Demonstration.enCours {
            coureurs = CourseEnDirect.demonstration
            return
        }
        // Un échec garde la liste d'avant : elle date au pire de trente secondes.
        guard let recus = try? await clubService.coureursEnCeMoment() else { return }
        coureurs = recus
        // Ce que le serveur confirme n'a plus besoin d'être retenu ici.
        encourages = encourages.filter { id in !recus.contains { $0.userId == id && $0.vientDEncourager } }
    }

    private func encourager(_ coureur: CoureurEnDirect) async {
        if Demonstration.enCours {
            encourages.insert(coureur.userId)
            return
        }
        envoiEnCours = coureur.userId
        defer { envoiEnCours = nil }
        do {
            switch try await clubService.encourager(userId: coureur.userId) {
            case .envoye:
                encourages.insert(coureur.userId)
                Haptics.success()
            case .dejaEnvoye:
                encourages.insert(coureur.userId)
            case .sortieTerminee:
                // Elle vient d'arriver : la rangée disparaît à la relecture.
                appState.toast(String(localized: "\(coureur.nom) vient de terminer sa sortie."))
                await charger()
            }
        } catch {
            appState.toast(String(localized: "Encouragement non envoyé : \(PanneReseau.motif(pour: error))."))
        }
    }
}
