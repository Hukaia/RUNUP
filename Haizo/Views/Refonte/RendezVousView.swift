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
    @Query(sort: \RunRecord.date, order: .reverse) private var sorties: [RunRecord]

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
                    ligne(jour, cle: jour.id == cle)
                    if jour.id != jours.last?.id {
                        Rectangle().fill(HZCouleur.filetFeuille).frame(height: HZRendezVous.filet)
                    }
                }
            }
            .padding(.top, HZEspace.sousUnTitre)
        }
    }

    private func ligne(_ jour: PlanSemaineModele.Jour, cle: Bool) -> some View {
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
                .fill(AccueilModele.intensite(de: jour.famille)?.point ?? HZCouleur.filetFeuille)
                .frame(width: HZRendezVous.point, height: HZRendezVous.point)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: HZRendezVous.sousLeJour) {
                Text(jour.titre)
                    .hzTexte(.c15, .gras)
                    .foregroundStyle(jour.estUnRepos ? HZCouleur.secondaireSurClair : HZCouleur.encre)
                    .lineLimit(1)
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
        }
        .padding(.vertical, HZRendezVous.margeDeLigne)
        .accessibilityElement(children: .combine)
    }

    /// La semaine qui se termine, en une ligne : ce qui a été fait, et le bilan complet derrière.
    private func laSemaineQuiFinit(_ semaine: RendezVousDuDimanche.Semaine) -> some View {
        let enCours = AdaptivePlanEngine.currentWeekRange(from: maintenant)
        let km = sorties.filter { enCours.contains($0.date) }.onFoot.reduce(0) { $0 + $1.distanceKm }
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
