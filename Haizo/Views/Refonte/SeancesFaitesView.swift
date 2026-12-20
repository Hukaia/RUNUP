import SwiftUI

/// « SÉANCES FAITES », sur la feuille du profil (chantiers Ladder, 20 décembre 2026).
///
/// Trois chiffres : les semaines tenues d'affilée, les séances faites du plan, le prochain palier.
/// Puis les médailles de bloc, la plus récente d'abord. Voir `SeancesFaites` pour les règles.
///
/// Rien sans programme ni bilan : un profil en course libre n'a pas de plan à tenir, et une
/// section vide lui ferait croire qu'il rate quelque chose.
struct SeancesFaitesView: View {
    let etat: SeancesFaites.Etat

    var body: some View {
        VStack(alignment: .leading, spacing: HZEspace.sousUnTitre) {
            HZTitreDeSection(titre: String(localized: "Séances faites"))
            HStack(alignment: .top, spacing: HZEspace.groupe) {
                chiffre(etat.semainesTenues.formatted(),
                        Pluriel.choisir(etat.semainesTenues, String(localized: "semaine tenue d'affilée"),
                                        String(localized: "semaines tenues d'affilée")))
                chiffre(etat.total.formatted(),
                        Pluriel.choisir(etat.total, String(localized: "séance faite du plan"),
                                        String(localized: "séances faites du plan")))
                if let prochain = etat.prochainPalier {
                    chiffre(prochain.formatted(),
                            Pluriel.choisir(prochain - etat.total,
                                            String(localized: "prochain palier, dans \(prochain - etat.total) séance"),
                                            String(localized: "prochain palier, dans \(prochain - etat.total) séances")))
                }
            }
            if etat.rienEncore {
                HZPhrase(texte: String(localized: "Une semaine est tenue quand toutes ses séances prévues sont faites. Chaque semaine terminée s'ajoute ici le lundi, et chaque bloc du programme mené au bout te donne sa médaille."))
            }
            if !etat.medailles.isEmpty {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: HZSeancesFaites.entreLesMedailles) {
                        ForEach(etat.medailles) { medaille in
                            tuile(medaille)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .padding(.top, HZSeancesFaites.sousLesChiffres)
            }
        }
        .padding(.top, HZProfil.entreSections)
    }

    private func chiffre(_ valeur: String, _ libelle: String) -> some View {
        VStack(alignment: .leading, spacing: HZSeancesFaites.sousLeChiffre) {
            Text(verbatim: valeur)
                .hzAffichage(.chiffreDeLigne)
                .foregroundStyle(HZCouleur.encre)
                .lineLimit(1)
            Text(libelle)
                .hzParagraphe(.c13, .medium, interligne: HZReglages.interligne)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Une médaille : le disque à l'accent quand toutes les séances du bloc sont faites, cerclé
    /// sinon. Le chiffre dit ce qui a été fait, la médaille reste : finir un bloc compte.
    private func tuile(_ medaille: MedailleDeBloc) -> some View {
        VStack(alignment: .leading, spacing: HZSeancesFaites.dansLaTuile) {
            ZStack {
                Circle()
                    .fill(medaille.pleine ? HZCouleur.accent : HZCouleur.surfaceClaire)
                // `strokeBorder` et non `stroke` : le contour reste DANS le disque. Tracé à
                // cheval sur le bord, sa moitié extérieure était coupée par la rangée défilante,
                // et les disques avaient le haut aplati (captures du build 1798).
                Circle()
                    .strokeBorder(medaille.pleine ? HZCouleur.accent : HZCouleur.filetGroupe,
                                  lineWidth: HZSeancesFaites.contourDuDisque)
                HZIcone(dessin: .trophee, cote: HZSeancesFaites.coteDuTrophee,
                        couleur: medaille.pleine ? HZCouleur.blanc : HZCouleur.encre)
            }
            .frame(width: HZSeancesFaites.disque, height: HZSeancesFaites.disque)
            Text(medaille.titre)
                .hzTexte(.c15, .gras)
                .foregroundStyle(HZCouleur.encre)
                .lineLimit(1)
            Text(String(localized: "\(medaille.faites) sur \(medaille.prevues) séances"))
                .hzTexte(.c13, .medium)
                .foregroundStyle(HZCouleur.secondaireSurClair)
            Text(Pluriel.choisir(medaille.semaines,
                                 String(localized: "\(medaille.semaines) semaine · \(mois(medaille.premierLundi))"),
                                 String(localized: "\(medaille.semaines) semaines · \(mois(medaille.premierLundi))")))
                .hzTexte(.c13, .medium)
                .foregroundStyle(HZCouleur.secondaireSurClair)
        }
        .frame(width: HZSeancesFaites.largeurDeTuile, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Le mois seul : « nov. 2026 » ne tenait pas après « 3 semaines » et finissait en « nov. 20… »
    /// (captures du build 1798). Les médailles sont rangées de la plus récente à la plus ancienne,
    /// l'année se devine.
    private func mois(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated))
    }
}
