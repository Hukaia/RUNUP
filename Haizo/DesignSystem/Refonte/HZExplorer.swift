import SwiftUI

/// LES PIÈCES D'EXPLORER : le champ qui ouvre la recherche, la carte d'un itinéraire en vedette, la
/// tuile d'une course. Les mesures sont celles du canvas « Explorer ».

/// LE CHAMP : une pilule claire, la loupe, une question et sa précision, et à droite un disque noir
/// de réglages. C'est tout entier un bouton qui mène à la carte de recherche.
struct HZChampDExploration: View {
    let question: String
    let precision: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: HZEspace.entreTuiles) {
                HZIcone(dessin: .recherche, cote: HZExplorer.coteDeLaLoupe, couleur: HZCouleur.encre)
                VStack(alignment: .leading, spacing: 0) {
                    Text(question).hzTexte(.c15, .gras)
                    Text(precision)
                        .hzTexte(.c12, .medium)
                        .foregroundStyle(HZCouleur.secondaireSurClair)
                }
                .foregroundStyle(HZCouleur.encre)
                .frame(maxWidth: .infinity, alignment: .leading)
                HZIcone(dessin: .curseurs, cote: HZExplorer.coteDesReglages, couleur: HZCouleur.blanc)
                    .frame(width: HZDiametre.filtre.rawValue, height: HZDiametre.filtre.rawValue)
                    .background(HZCouleur.aplat, in: Circle())
            }
            .padding(.leading, HZEspace.groupe)
            .padding(.trailing, HZExplorer.margeDuDisque)
            .frame(height: HZExplorer.hauteurDuChamp)
            .background(HZCouleur.surfaceClaire, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// L'ITINÉRAIRE EN VEDETTE : un grand bloc noir, le tracé en accent, une pastille d'où il est et sa
/// distance en très grand. Le tracé est le vrai parcours, ramené dans un carré à droite du bloc.
struct HZCarteDItineraire: View {
    let distance: String
    let pastille: String?
    /// Le parcours dans [0, 1] × [0, 1], voir `HZMiniatureDeSortie.normaliser`.
    let trace: [CGPoint]
    let nom: String
    /// Plus basse dans la rangée « Autour de toi », où plusieurs cartes se suivent.
    var hauteur: CGFloat = HZExplorer.hauteurDeLaCarte
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: hauteur)
                .background {
                    RoundedRectangle(cornerRadius: HZRayon.feuille, style: .circular)
                        .fill(HZCouleur.noir)
                        .overlay { traceDessinee }
                }
                .overlay(alignment: .topLeading) {
                    if let pastille {
                        HZPilule(texte: pastille, style: .etiquetteGrasse, fond: HZCouleur.voile)
                            .padding(HZExplorer.margeDeLaPastille)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    Text(verbatim: distance)
                        .hzAffichage(.heros)
                        .foregroundStyle(HZCouleur.blanc)
                        .lineLimit(1)
                        .minimumScaleFactor(HZExplorer.reductionDeLaDistance)
                        .padding(.leading, HZExplorer.margeDeLaDistance)
                        .padding(.bottom, HZExplorer.sousLaDistance)
                }
                .contentShape(RoundedRectangle(cornerRadius: HZRayon.feuille, style: .circular))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nom)
    }

    private var traceDessinee: some View {
        Canvas { contexte, taille in
            guard trace.count > 1 else { return }
            let zone = CGRect(x: taille.width * HZExplorer.traceX, y: taille.height * HZExplorer.traceY,
                              width: taille.width * HZExplorer.traceLargeur,
                              height: taille.height * HZExplorer.traceHauteur)
            let cote = min(zone.width, zone.height)
            let origine = CGPoint(x: zone.midX - cote / HZExplorer.moitie, y: zone.midY - cote / HZExplorer.moitie)
            var chemin = Path()
            for (index, point) in trace.enumerated() {
                let position = CGPoint(x: origine.x + point.x * cote, y: origine.y + point.y * cote)
                if index == 0 { chemin.move(to: position) } else { chemin.addLine(to: position) }
            }
            contexte.stroke(chemin, with: .color(HZCouleur.accent),
                            style: StrokeStyle(lineWidth: HZExplorer.traitDuTrace, lineCap: .round,
                                               lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

/// TA COURSE, EN TÊTE DE « POUR TOI » : le motif de sa discipline, l'étiquette en haut, le compte à
/// rebours en très grand en bas. La même carte que celle d'un itinéraire, pour que les deux départs de
/// la page se lisent de la même façon ; le nom et le reste se posent dessous.
struct HZCarteDeTaCourse: View {
    let pastille: String
    let decompte: String
    let discipline: HZDiscipline
    let nom: String
    let action: () -> Void

    var body: some View {
        let forme = RoundedRectangle(cornerRadius: HZRayon.feuille, style: .circular)
        Button(action: action) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: HZExplorer.hauteurDeLaCarte)
                .background { HZMotifDeDiscipline(discipline: discipline).clipShape(forme) }
                // En pile et non en superposition alignée, comme l'en-tête de `HZTuileDeCourse` :
                // alignée au coin, l'étiquette remontait au-dessus du bord de la carte (capture
                // Refonte du 29 décembre).
                .overlay {
                    VStack(alignment: .leading, spacing: 0) {
                        HZPilule(texte: pastille, style: .etiquetteGrasse, fond: HZCouleur.voile)
                        Spacer(minLength: 0)
                    }
                    .padding(HZExplorer.margeDeLaPastille)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .overlay(alignment: .bottomLeading) {
                    Text(verbatim: decompte)
                        .hzAffichage(.carte)
                        .foregroundStyle(HZCouleur.blanc)
                        .lineLimit(1)
                        .minimumScaleFactor(HZExplorer.reductionDeLaDistance)
                        .padding(.horizontal, HZExplorer.margeDeLaDistance)
                        .padding(.bottom, HZExplorer.sousLaDistance)
                }
                .contentShape(forme)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(nom), \(decompte)")
    }
}

/// LA TUILE D'UNE COURSE : un carré de couleur avec le jour en haut à gauche et la distance en grand
/// en bas, puis le nom de la course et une ligne sur qui la prépare.
struct HZTuileDeCourse: View {
    /// L'en-tête, en haut à gauche : le jour d'une course (« 31 décembre »), ou le mot d'une tuile
    /// qui n'en est pas une (« Club »).
    let entete: String
    let distance: String
    let nom: String
    let note: String?
    let couleur: Color
    /// La largeur de l'affiche dans un défilement horizontal ; `nil` dans une grille, qui la décide.
    var largeur: CGFloat? = HZExplorer.largeurDeLaTuile
    /// La discipline de la course : sa couleur et son motif remplacent `couleur` (voir `HZDiscipline`).
    /// `nil` pour une tuile qui n'est pas une course (un club, « Rejoindre un club »).
    var discipline: HZDiscipline? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: HZEspace.entrePilules) {
                Color.clear
                    .frame(height: HZExplorer.hauteurDeLaTuile)
                    .background { fondDeLAffiche }
                    // En pile et non en superposition alignée : la boîte de ligne de `hzTexte` déplace
                    // son repère haut, et superposée au coin elle remontait à 1,5 point du bord au
                    // lieu des 14 du canvas. Dans une pile, la place vient des tailles, pas du repère.
                    .overlay {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(entete)
                                .hzTexte(.c13, .semi)
                                .foregroundStyle(HZCouleur.blanc)
                            Spacer(minLength: 0)
                        }
                        .padding(HZExplorer.margeDeLaTuile)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .overlay(alignment: .bottomLeading) {
                        Text(verbatim: distance)
                            .hzAffichage(.tuileDeCourse)
                            .foregroundStyle(HZCouleur.blanc)
                            .lineLimit(1)
                            .minimumScaleFactor(HZExplorer.reductionDeLaDistance)
                            .padding(.horizontal, HZExplorer.margeDeLaTuile)
                            .padding(.bottom, HZExplorer.sousLaDistanceDeTuile)
                    }
                VStack(alignment: .leading, spacing: 0) {
                    Text(nom).hzTexte(.c15, .gras).foregroundStyle(HZCouleur.encre)
                    if let note {
                        Text(note).hzTexte(.c13, .medium).foregroundStyle(HZCouleur.secondaireSurClair)
                    }
                }
            }
            .frame(width: largeur, alignment: .leading)
            .frame(maxWidth: largeur == nil ? .infinity : nil, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    /// Le fond de l'affiche : le motif de la discipline quand c'est une course, la couleur sinon.
    @ViewBuilder private var fondDeLAffiche: some View {
        let forme = RoundedRectangle(cornerRadius: HZRayon.tuile, style: .circular)
        if let discipline {
            HZMotifDeDiscipline(discipline: discipline).clipShape(forme)
        } else {
            forme.fill(couleur)
        }
    }
}
