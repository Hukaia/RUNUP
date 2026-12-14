import SwiftUI

/// L'affiche de la course, à sa taille d'origine (360 × 640). Voir `AfficheDeLaCourse`.
///
/// Deux états : en préparation, sur le noir, les jours suivis à l'accent, aujourd'hui en blanc,
/// les jours manqués cerclés et les jours à venir éteints ; finisher, sur l'accent, la mosaïque
/// à l'encre et le temps en très grand.
struct AfficheDeLaCourseVue: View {
    let nom: String
    let date: Date
    let etiquette: String
    let jours: [AfficheDeLaCourse.Jour]
    /// Le temps de la course, une fois courue. Fait passer l'affiche en finisher.
    var temps: String? = nil

    private var finisher: Bool { temps != nil }
    private var fond: Color { finisher ? HZCouleur.accent : HZCouleur.noir }
    private var encre: Color { finisher ? HZCouleur.encreSurAccent : HZCouleur.blanc }
    private var secondaire: Color { finisher ? HZCouleur.encreSurAccent : HZCouleur.secondaireSurSombre }
    private var suivis: Int { AfficheDeLaCourse.suivis(jours) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                HZPilule(texte: finisher ? String(localized: "Finisher") : String(localized: "Ton objectif"),
                         fond: finisher ? HZCouleur.aplat : HZCouleur.surfaceSombre)
                Spacer(minLength: 0)
                Text(verbatim: "Haizo")
                    .hzAffichage(.badge)
                    .foregroundStyle(encre)
            }
            Text(nom)
                .hzAffichage(.titreDeCarte)
                .foregroundStyle(encre)
                .lineLimit(HZAffiche.lignesDuTitre)
                .minimumScaleFactor(HZAffiche.reductionDuNombre)
                .padding(.top, HZAffiche.auDessusDuTrace)
            Text(date.formatted(.dateTime.weekday(.abbreviated).day().month(.wide).year()))
                .hzTexte(.c15, .semi)
                .foregroundStyle(secondaire)
                .padding(.top, HZAffiche.entreLeTitreEtLaLigne)
            Spacer(minLength: 0)
            MosaiqueDeLaCourse(etiquette: etiquette, jours: jours, finisher: finisher)
            Spacer(minLength: 0)
            pied
        }
        .padding(HZAffiche.marge)
        .frame(width: HZAffiche.largeur, height: HZAffiche.hauteur)
        .background(fond)
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texteAccessible)
    }

    @ViewBuilder private var pied: some View {
        if let temps {
            Text(temps)
                .hzAffichage(.resume)
                .foregroundStyle(encre)
                .lineLimit(1)
                .minimumScaleFactor(HZAffiche.reductionDuNombre)
            Text(String(localized: "\(suivis) jours suivis sur \(jours.count)"))
                .hzTexte(.c15, .gras)
                .foregroundStyle(encre)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: HZAffiche.entreLeNombreEtLeTitre) {
                Text(verbatim: "\(suivis)")
                    .hzAffichage(.record)
                    .foregroundStyle(HZCouleur.accent)
                Text(String(localized: "jours sur \(jours.count)"))
                    .hzTexte(.c20, .gras)
                    .foregroundStyle(encre)
            }
            Text(String(localized: "Chaque jour de plan suivi pose une case, repos compris."))
                .hzTexte(.c13, .medium)
                .foregroundStyle(secondaire)
                .padding(.top, HZAffiche.entreLeTitreEtLaLigne)
        }
    }

    private var texteAccessible: String {
        if let temps {
            return String(localized: "Affiche de finisher : \(nom), \(temps), \(suivis) jours suivis sur \(jours.count)")
        }
        return String(localized: "Affiche de ta course : \(nom), \(suivis) jours suivis sur \(jours.count)")
    }
}

/// La mosaïque seule : le grand chiffre fait de cases, une case par jour (en proportion).
struct MosaiqueDeLaCourse: View {
    let jours: [AfficheDeLaCourse.Jour]
    let finisher: Bool
    /// Calculée à la construction et pas à l'apparition : `ImageRenderer`, qui rend l'image à
    /// partager, ne déclenche ni `onAppear` ni `task`.
    private let grille: HZMosaique.Grille?

    init(etiquette: String, jours: [AfficheDeLaCourse.Jour], finisher: Bool = false) {
        self.jours = jours
        self.finisher = finisher
        self.grille = HZMosaique.grille(etiquette, cible: jours.count)
    }

    var body: some View {
        Canvas { contexte, taille in
            guard let grille else { return }
            let echelle = HZMosaique.echelle(grille, dans: taille)
            let decalageY = (taille.height - grille.rapport * echelle) / HZAffiche.moitie
            let cote = grille.pas * echelle * HZMosaique.remplissage
            for (rang, centre) in grille.centres.enumerated() {
                let jour = jours.isEmpty ? .aVenir
                    : jours[HZMosaique.jour(deLaCase: rang, cases: grille.centres.count, jours: jours.count)]
                let cadre = CGRect(x: centre.x * echelle - cote / HZAffiche.moitie,
                                   y: decalageY + centre.y * echelle - cote / HZAffiche.moitie,
                                   width: cote, height: cote)
                let forme = Path(roundedRect: cadre, cornerRadius: cote * HZMosaique.arrondi)
                switch jour {
                case .suivi:
                    contexte.fill(forme, with: .color(finisher ? HZCouleur.encreSurAccent : HZCouleur.accent))
                case .aujourdhui:
                    contexte.fill(forme, with: .color(HZCouleur.blanc))
                case .manque:
                    contexte.stroke(forme, with: .color(finisher ? HZCouleur.encreSurAccent : HZCouleur.pointEteint),
                                    lineWidth: HZAffiche.traitDUnJourManque)
                case .aVenir:
                    contexte.fill(forme, with: .color(finisher ? HZCouleur.voile : HZCouleur.surfaceSombre))
                }
            }
        }
        .aspectRatio(HZMosaique.largeurSurHauteur(grille), contentMode: .fit)
        .accessibilityHidden(true)
    }
}
