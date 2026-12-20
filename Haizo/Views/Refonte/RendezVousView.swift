import SwiftUI
import SwiftData

/// LE RENDEZ-VOUS DU DIMANCHE : la semaine qui vient, présentée par le coach. Voir
/// `RendezVousDuDimanche`.
///
/// En haut, sur le noir : le nombre de séances en grand, la semaine du programme et son bloc. Sur
/// la feuille : le mot du coach, les sept jours, et la semaine qui se termine en une ligne qui
/// mène à son bilan. Un seul bouton pour refermer : « C'est parti ».
///
/// Le dimanche à partir de 18 h, c'est la semaine qui vient. Ouvert un autre jour (depuis la
/// notification de la veille, un lundi matin), c'est la semaine en cours, sans comparaison.
struct RendezVousView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduireLeMouvement
    @Query(sort: \RunRecord.date, order: .reverse) private var sorties: [RunRecord]
    /// Le jour déroulé, s'il y en a un : un seul à la fois, la liste reste lisible.
    @State private var deroule: Int?

    private var profile: UserProfile { appState.profile }
    private var maintenant: Date { Demonstration.maintenant }

    private var semaine: RendezVousDuDimanche.Semaine? {
        if RendezVousDuDimanche.estOuvert(maintenant: maintenant),
           let aVenir = RendezVousDuDimanche.aVenir(profile, maintenant: maintenant) {
            return aVenir
        }
        return RendezVousDuDimanche.enCours(profile, maintenant: maintenant)
    }

    var body: some View {
        HZPage {
            hautDePage
        } contenu: {
            feuille
        }
        .onAppear {
            RendezVousDuDimanche.marquerVu(maintenant)
            #if DEBUG
            // `--deroule` : la séance clé ouverte, pour la photographier.
            if CaptureSeed.derouleDemande, let semaine {
                deroule = RendezVousDuDimanche.seanceCle(semaine.jours)?.weekday
            }
            #endif
        }
    }

    // MARK: - Le haut, sur le noir

    private var hautDePage: some View {
        VStack(alignment: .leading, spacing: 0) {
            HZCommandesDuHaut(retour: { dismiss() }) { EmptyView() }
            VStack(alignment: .leading, spacing: 0) {
                Text(semaine?.mouvement == .enCours ? String(localized: "Ta semaine")
                                                    : String(localized: "La semaine qui vient"))
                    .hzAffichage(.titreDEcran)
                    .foregroundStyle(HZCouleur.blanc)
                if let semaine {
                    Text(sousTitre(semaine))
                        .hzTexte(.c15, .semi)
                        .foregroundStyle(HZCouleur.secondaireSurSombre)
                    Text(verbatim: "\(semaine.seances)")
                        .hzAffichage(.total)
                        .hzVedette()
                        .lineLimit(1)
                        .padding(.leading, -HZStats.debordDuTotal)
                    HStack(spacing: HZEspace.entreCommandes) {
                        Text(Pluriel.choisir(semaine.seances, String(localized: "séance"), String(localized: "séances")))
                            .hzTexte(.c20, .gras)
                            .foregroundStyle(HZCouleur.blanc)
                        if semaine.minutes > 0 {
                            HZPilule(texte: PaceModel.formatTotalDuration(semaine.secondes),
                                     style: .etiquetteGrasse)
                        }
                    }
                    .padding(.top, HZStats.sousLeTotal)
                }
            }
            .padding(.horizontal, HZEspace.margeDeTitre)
            .padding(.top, HZHub.sousLesCommandes)
            .padding(.bottom, HZRendezVous.sousLeHaut)
        }
    }

    /// « Semaine 8 sur 12 · Spécifique · 22 au 28 décembre ».
    private func sousTitre(_ semaine: RendezVousDuDimanche.Semaine) -> String {
        let periode = PlanSemaineModele.periode(lundi: semaine.lundi)
        let dates = periode.surDeuxMois
            ? String(localized: "\(periode.premierJour) \(periode.moisDuPremier) au \(periode.dernierJour) \(periode.moisDuDernier)")
            : String(localized: "\(periode.premierJour) au \(periode.dernierJour) \(periode.moisDuDernier)")
        let numero = semaine.total.map { String(localized: "Semaine \(semaine.numero) sur \($0)") }
            ?? String(localized: "Semaine \(semaine.numero)")
        return "\(numero) · \(semaine.bloc.label) · \(dates)"
    }

    // MARK: - La feuille

    private var feuille: some View {
        VStack(alignment: .leading, spacing: HZEspace.entreSections) {
            if let semaine {
                let mot = RendezVousDuDimanche.motDuCoach(semaine)
                if !mot.isEmpty { HZBandeauDuCoach(texte: mot) }
                lesSeptJours(semaine)
                if semaine.mouvement != .enCours { laSemaineQuiFinit(semaine) }
            } else {
                Text(String(localized: "Pas de programme en cours : ta semaine se construit dès que tu en choisis un."))
                    .hzParagraphe(.c15, .medium, interligne: HZBandeauDuCoach.interligne)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HZBoutonPilule(libelle: String(localized: "C'est parti"), etendu: true) { dismiss() }
        }
    }

    private func lesSeptJours(_ semaine: RendezVousDuDimanche.Semaine) -> some View {
        let jours = PlanSemaineModele.jours(semaine.jours, aujourdHui: RendezVousDuDimanche.aucunJour, lundi: semaine.lundi,
                                            titreDuRepos: String(localized: "Repos"))
        let cle = RendezVousDuDimanche.seanceCle(semaine.jours)?.weekday
        return VStack(alignment: .leading, spacing: 0) {
            HZTitreDeSection(titre: String(localized: "Tes sept jours"))
            VStack(spacing: 0) {
                ForEach(jours) { jour in
                    let seance = semaine.jours.first { $0.weekday == jour.id }?.session
                    ligne(jour, cle: jour.id == cle, seance: jour.estUnRepos ? nil : seance)
                    if jour.id != jours.last?.id {
                        Rectangle().fill(HZCouleur.filetFeuille).frame(height: HZRendezVous.filet)
                    }
                }
            }
            .padding(.top, HZEspace.sousUnTitre)
        }
    }

    /// Un jour, et son déroulé quand on le touche. Un repos ne se déroule pas.
    private func ligne(_ jour: PlanSemaineModele.Jour, cle: Bool, seance: WorkoutSession?) -> some View {
        let ouvert = deroule == jour.id && seance != nil
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                guard seance != nil else { return }
                Haptics.selection()
                withAnimation(HZMouvement.respecter(reduireLeMouvement, HZMouvement.ressort)) {
                    deroule = ouvert ? nil : jour.id
                }
            } label: {
                enTete(jour, cle: cle, deroulable: seance != nil, ouvert: ouvert)
            }
            .buttonStyle(.plain)
            .accessibilityHint(seance == nil ? "" : (ouvert ? String(localized: "Touche pour replier")
                                                            : String(localized: "Touche pour voir le déroulé")))
            if ouvert, let seance {
                leDeroule(seance)
                    .padding(.leading, HZRendezVous.largeurDuJour + HZEspace.groupe)
                    .padding(.bottom, HZRendezVous.margeDeLigne)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipped()
    }

    private func enTete(_ jour: PlanSemaineModele.Jour, cle: Bool, deroulable: Bool, ouvert: Bool) -> some View {
        HStack(alignment: .center, spacing: HZEspace.groupe) {
            VStack(alignment: .leading, spacing: HZRendezVous.sousLeJour) {
                Text(RendezVousDuDimanche.nomDuJour(jour.id).capitalized)
                    .hzTexte(.c13, .gras)
                    .foregroundStyle(HZCouleur.encre)
                Text(jour.date.formatted(.dateTime.day().month(.abbreviated)))
                    .hzTexte(.c12, .medium)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
            }
            .frame(width: HZRendezVous.largeurDuJour, alignment: .leading)
            Circle()
                // Un repos : un point à peine marqué, la couleur du filet. Le point éteint de
                // l'accueil est fait pour le noir, il pesait sur la feuille blanche.
                // Le seuil, le fractionné et le renforcement n'ont pas de teinte d'intensité : ils
                // se peignent à l'accent, comme partout ailleurs (`AccueilModele.intensite`). Ils
                // tombaient sur la couleur du repos : relevé sur les captures du build 1794.
                .fill(jour.estUnRepos ? HZCouleur.filetFeuille
                                      : AccueilModele.intensite(de: jour.famille)?.point ?? HZCouleur.accent)
                .frame(width: HZRendezVous.point, height: HZRendezVous.point)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: HZRendezVous.sousLeJour) {
                Text(jour.titre)
                    .hzTexte(.c15, .gras)
                    .foregroundStyle(jour.estUnRepos ? HZCouleur.secondaireSurClair : HZCouleur.encre)
                    // Fermé, une ligne. Ouvert, le titre entier : « Fractionné léger 5 × 5… » au-
                    // dessus du détail de ces cinq fois ne se lisait pas.
                    .lineLimit(ouvert ? nil : HZRendezVous.lignesDuTitreFerme)
                    .fixedSize(horizontal: false, vertical: ouvert)
                if !jour.mesures.isEmpty {
                    Text(jour.mesures.map(AppState.texteDeLaMesure).joined(separator: " · "))
                        .hzTexte(.c13, .medium)
                        .foregroundStyle(HZCouleur.secondaireSurClair)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if cle {
                // Sur la feuille : la pilule d'aplat, noire le jour et grise la nuit, son texte blanc.
                HZPilule(texte: String(localized: "Clé"), style: .etiquetteGrasse, fond: HZCouleur.aplat)
            }
            if deroulable {
                HZIcone(dessin: .chevron, cote: HZRendezVous.coteDuChevron, couleur: HZCouleur.secondaireSurClair)
                    .rotationEffect(.degrees(ouvert ? HZRendezVous.chevronOuvert : HZRendezVous.chevronFerme))
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, HZRendezVous.margeDeLigne)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// Le déroulé d'une séance : son principe en une phrase, ses blocs dessinés, puis ses pas en
    /// clair. Le vélo, la natation, le HYROX et le renforcement n'ont pas de pas à la minute : la
    /// phrase suffit.
    private func leDeroule(_ seance: WorkoutSession) -> some View {
        let blocs = SeanceEnBlocs.blocs(dureeMinutes: seance.durationMinutes, intervalles: seance.intervals,
                                        allure: seance.pace, zone: seance.zone,
                                        estUnRenforcement: seance.kind?.estUnRenforcement ?? false)
        let lignes = SeanceStructuree.depuis(seance)?.lignes() ?? []
        return VStack(alignment: .leading, spacing: HZEspace.entreCommandes) {
            Text(seance.displaySubtitle)
                .hzParagraphe(.c14, .medium, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
            if !blocs.isEmpty {
                HZBlocsDeSeance(blocs: blocs)
            }
            if !lignes.isEmpty {
                VStack(alignment: .leading, spacing: HZRendezVous.entreLesPas) {
                    ForEach(lignes) { ligne in
                        HStack(alignment: .firstTextBaseline, spacing: HZEspace.entrePilules) {
                            Text(ligne.libelle)
                                .hzTexte(.c14, ligne.intensite == .effort || ligne.intensite == nil ? .gras : .semi)
                                .foregroundStyle(HZCouleur.encre)
                            Spacer(minLength: 0)
                            Text(ligne.detail)
                                .hzTexte(.c14, .medium, tabulaire: true)
                                .foregroundStyle(HZCouleur.secondaireSurClair)
                        }
                        .padding(.leading, ligne.dansLaRepetition ? HZRendezVous.retraitDeRepetition : HZRendezVous.sansRetrait)
                    }
                }
            }
        }
    }

    /// La semaine qui se termine, en une ligne : ce qui a été fait, et le bilan complet derrière.
    private func laSemaineQuiFinit(_ semaine: RendezVousDuDimanche.Semaine) -> some View {
        let enCours = AdaptivePlanEngine.currentWeekRange(from: maintenant)
        let km = sorties.filter { enCours.contains($0.date) }.onFoot.reduce(0) { $0 + $1.distanceKm }
        // Les semaines tenues d'affilée, celle qui se termine comprise quand elle l'est (voir
        // `SeancesFaites`). Rien à dire à zéro : la ligne du dessus dit déjà ce qui a été fait.
        let tenues = SeancesFaites.etat(appState.profile, maintenant: maintenant).semainesTenues
        return Button {
            dismiss()
            appState.go(.weeklyRecap)
        } label: {
            HStack(spacing: HZEspace.groupe) {
                VStack(alignment: .leading, spacing: HZRendezVous.sousLeJour) {
                    Text(String(localized: "La semaine qui se termine"))
                        .hzTexte(.c13, .semi)
                        .foregroundStyle(HZCouleur.secondaireSurClair)
                    Text(String(localized: "\(semaine.faites) séances sur \(semaine.prevues) · \(String(format: "%.1f", locale: Locale.current, km)) km"))
                        .hzTexte(.c15, .gras)
                        .foregroundStyle(HZCouleur.encre)
                    if tenues > 0 {
                        Text(Pluriel.choisir(tenues, String(localized: "\(tenues) semaine tenue d'affilée"),
                                             String(localized: "\(tenues) semaines tenues d'affilée")))
                            .hzTexte(.c13, .semi)
                            .foregroundStyle(HZCouleur.secondaireSurClair)
                    }
                }
                Spacer(minLength: 0)
                Text(String(localized: "Le bilan"))
                    .hzTexte(.c14, .gras)
                    .foregroundStyle(HZCouleur.encre)
            }
            .padding(.horizontal, HZEspace.groupe)
            .padding(.vertical, HZEspace.entreCommandes)
            .background(HZCouleur.surfaceClaire,
                        in: RoundedRectangle(cornerRadius: HZRayon.proposition, style: .circular))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
