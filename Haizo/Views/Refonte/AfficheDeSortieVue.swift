import SwiftUI

/// Le dessin d'une affiche, à sa taille d'origine (360 × 640). Voir `AfficheDeSortie` pour ce
/// qu'elle dit et `HZAffiche` pour ses mesures et ses couleurs.
///
/// Elle se dessine à taille fixe et se réduit par `AfficheReduite` : une affiche de la collection
/// est la même affiche, en plus petit, pas une mise en page à part qui finirait par diverger.
struct AfficheDeSortieVue: View {
    let affiche: AfficheDeSortie

    private var palette: HZAffiche.Palette { HZAffiche.palette(affiche.teinte) }

    var body: some View {
        ZStack(alignment: .top) {
            palette.fond
            if affiche.bandesHyrox { bandes }
            VStack(alignment: .leading, spacing: 0) {
                entete
                contenu
                barres
            }
            .padding(.horizontal, HZAffiche.marge)
            .padding(.vertical, HZAffiche.margeDuHaut)
        }
        .frame(width: HZAffiche.largeur, height: HZAffiche.hauteur)
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Affiche numéro \(affiche.numero) : \(affiche.nombre) \(affiche.unite ?? ""), \(affiche.titre), \(affiche.ligne)"))
    }

    // MARK: - Les morceaux

    private var entete: some View {
        HStack {
            Text(verbatim: "Haizo")
                .hzAffichage(.badge)
            Spacer(minLength: 0)
            Text(String(localized: "Nº \(affiche.numero)"))
                .hzAffichage(.badge)
        }
        .foregroundStyle(palette.encre)
    }

    @ViewBuilder private var contenu: some View {
        if affiche.trace.isEmpty {
            Spacer(minLength: 0)
            texte
        } else {
            switch affiche.composition {
            case .traceEnHaut:
                trace(hauteur: HZAffiche.hauteurDuTrace)
                Spacer(minLength: 0)
                texte
            case .nombreEnHaut:
                texte
                    .padding(.top, HZAffiche.auDessusDuTrace)
                trace(hauteur: HZAffiche.hauteurDuTraceSousLeNombre)
                Spacer(minLength: 0)
            case .traceAmple:
                trace(hauteur: HZAffiche.hauteurDuTraceAmple)
                Spacer(minLength: 0)
                texte
            }
        }
    }

    private var texte: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: HZAffiche.entreLeNombreEtLeTitre) {
                Text(affiche.nombre)
                    .hzAffichage(.resume)
                    .foregroundStyle(palette.chiffre)
                    .lineLimit(1)
                    .minimumScaleFactor(HZAffiche.reductionDuNombre)
                if let unite = affiche.unite {
                    Text(unite)
                        .hzAffichage(.mesure)
                        .foregroundStyle(palette.chiffre)
                }
            }
            Text(affiche.titre)
                .hzTexte(.c17, .gras)
                .foregroundStyle(palette.encre)
                .lineLimit(HZAffiche.lignesDuTitre)
                .padding(.top, HZAffiche.entreLeNombreEtLeTitre)
            Text(affiche.ligne)
                .hzTexte(.c13, .medium)
                .foregroundStyle(palette.encre)
                .lineLimit(1)
                .padding(.top, HZAffiche.entreLeTitreEtLaLigne)
        }
    }

    private func trace(hauteur: CGFloat) -> some View {
        Canvas { contexte, taille in
            let (origine, cote) = HZAffiche.carreDuTrace(dans: taille)
            var chemin = Path()
            for (rang, point) in affiche.trace.enumerated() {
                let p = CGPoint(x: origine.x + point.x * cote, y: origine.y + point.y * cote)
                if rang == 0 { chemin.move(to: p) } else { chemin.addLine(to: p) }
            }
            let style = { (largeur: CGFloat) in
                StrokeStyle(lineWidth: largeur, lineCap: .round, lineJoin: .round)
            }
            contexte.stroke(chemin, with: .color(palette.lisere), style: style(HZAffiche.traitDuLisere))
            contexte.stroke(chemin, with: .color(palette.trace), style: style(HZAffiche.traitDuTrace))
        }
        .frame(height: hauteur)
        .padding(.top, HZAffiche.auDessusDuTrace)
    }

    @ViewBuilder private var barres: some View {
        if !affiche.barres.isEmpty {
            HStack(alignment: .bottom, spacing: HZAffiche.entreLesBarres) {
                ForEach(Array(affiche.barres.enumerated()), id: \.offset) { _, hauteur in
                    Rectangle()
                        .fill(palette.barre)
                        .frame(height: HZAffiche.hauteurDesBarres * hauteur)
                }
            }
            .frame(height: HZAffiche.hauteurDesBarres, alignment: .bottom)
            .padding(.top, HZAffiche.auDessusDesBarres)
        }
    }

    /// HYROX sans tracé : huit bandes, une par station, une sur deux voilée.
    private var bandes: some View {
        VStack(spacing: 0) {
            ForEach(0..<HZAffiche.bandesHyrox, id: \.self) { rang in
                Rectangle().fill(HZAffiche.bandeVoilee(rang) ? HZCouleur.voile : Color.clear)
            }
        }
        .frame(height: HZAffiche.hauteurDesBandes)
        .padding(.top, HZAffiche.auDessusDesBandes)
    }
}

/// Une affiche de 360 × 640 réduite à la largeur qu'on lui donne, proportions gardées. Le dessin
/// reste celui de la taille d'origine : seule l'échelle change. Sert à l'affiche d'une sortie
/// comme à celle de la course.
struct AfficheAReduire<Contenu: View>: View {
    var rayon: CGFloat = HZAffiche.rayonDansLApp
    @ViewBuilder let contenu: () -> Contenu

    var body: some View {
        GeometryReader { geo in
            contenu()
                .scaleEffect(geo.size.width / HZAffiche.largeur, anchor: .topLeading)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .aspectRatio(HZAffiche.taille, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: rayon, style: .continuous))
    }
}

/// L'affiche d'une sortie, réduite.
struct AfficheReduite: View {
    let affiche: AfficheDeSortie
    var rayon: CGFloat = HZAffiche.rayonDansLApp

    var body: some View {
        AfficheAReduire(rayon: rayon) { AfficheDeSortieVue(affiche: affiche) }
    }
}

extension AfficheDeSortie {
    /// L'affiche d'une sortie enregistrée. `numero` : son rang dans l'historique.
    static func de(_ course: RunRecord, numero: Int) -> AfficheDeSortie {
        let trace = (StoryDeSortie.traceAPartager(course.route) ?? []).map { (lat: $0.lat, lng: $0.lng) }
        return composer(date: course.date, distanceKm: course.distanceKm,
                        dureeSecondes: course.durationSeconds, splits: course.splits,
                        traceRognee: trace, discipline: course.discipline,
                        estHyrox: course.sessionKind?.rawValue.hasPrefix("hyrox") ?? false,
                        titre: course.titreAffiche, deniveleM: course.elevationGainM, numero: numero)
    }

}
