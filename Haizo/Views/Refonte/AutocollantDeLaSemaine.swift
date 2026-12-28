import SwiftUI

/// L'AUTOCOLLANT DE LA SEMAINE (28 décembre 2026) : la semaine en une image, à poser sur une story.
///
/// Strava propose depuis avril 2026 des autocollants de série à partager. Le partage du bilan de
/// la semaine, ici, n'envoyait qu'une phrase et un lien. L'autocollant montre ce qu'une phrase ne
/// montre pas : les sept jours en barres, les kilomètres en grand, les séances, le temps et la
/// série. Il est rendu à part, à taille fixe (`HZAutocollant`), et part avec la phrase.
struct AutocollantDeLaSemaine: View {
    let kilometres: Double
    /// Sept valeurs, du lundi au dimanche.
    let kilometresParJour: [Double]
    let seances: Int
    let secondes: Int
    let serie: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(String(localized: "Ma semaine"))
                .hzTexte(.c15, .gras)
                .foregroundStyle(HZCouleur.secondaireSurSombre)
            HStack(alignment: .firstTextBaseline, spacing: HZEspace.entrePilules) {
                Text(verbatim: String(format: "%.1f", locale: Locale.current, kilometres))
                    .hzAffichage(.chiffre)
                    .hzVedette()
                Text(verbatim: "km").hzTexte(.c20, .gras)
            }
            .padding(.top, HZAutocollant.sousLeChiffre)
            barres
                .padding(.top, HZAutocollant.avantLesBarres)
            Text(ligne)
                .hzTexte(.c14, .semi)
                .foregroundStyle(HZCouleur.secondaireSurSombre)
                .padding(.top, HZAutocollant.avantLaLigne)
            HStack(spacing: HZEspace.entrePilules) {
                HZIcone(dessin: .marque, cote: HZAutocollant.coteDeLaMarque, couleur: HZCouleur.blanc)
                MotDeMarque(tuile: HZAutocollant.coteDeLaMarque).foregroundStyle(HZCouleur.blanc)
            }
            .padding(.top, HZAutocollant.avantLaMarque)
        }
        .foregroundStyle(HZCouleur.blanc)
        .padding(HZAutocollant.marge)
        .frame(width: HZAutocollant.largeur, alignment: .leading)
        .background(HZCouleur.noir, in: RoundedRectangle(cornerRadius: HZAutocollant.rayon, style: .continuous))
    }

    private var ligne: String {
        let s = Pluriel.choisir(seances, String(localized: "\(seances) séance"), String(localized: "\(seances) séances"))
        var morceaux = [s, TimeFormat.duree(secondes)]
        if serie > 0 { morceaux.append(String(localized: "série de \(serie) j")) }
        return morceaux.joined(separator: " · ")
    }

    private var barres: some View {
        let maximum = max(kilometresParJour.max() ?? 1, 1)
        return VStack(spacing: HZEspace.entrePilules) {
            HStack(alignment: .bottom, spacing: HZStats.ecartDesBarres) {
                ForEach(kilometresParJour.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: HZStats.rayonDUneBarre, style: .circular)
                        .fill(kilometresParJour[i] > 0 ? HZCouleur.accent : HZCouleur.pointEteint)
                        .frame(height: max(HZStats.hauteurMiniDUneBarre, kilometresParJour[i] / maximum * HZAutocollant.hauteurDesBarres))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: HZAutocollant.hauteurDesBarres, alignment: .bottom)
            HStack(spacing: HZStats.ecartDesBarres) {
                ForEach(DayStatus.letters.indices, id: \.self) { i in
                    Text(DayStatus.letters[i])
                        .hzTexte(.c12, .gras)
                        .foregroundStyle(HZCouleur.secondaireSurSombre)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}
