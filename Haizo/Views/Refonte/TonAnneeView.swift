import SwiftUI
import SwiftData

/// TON ANNÉE (28 décembre 2026). Le bilan de l'année, page par page, en plein écran sur le noir,
/// chaque page partageable en image au format d'une story. Le calcul est dans `BilanDeLAnnee` ;
/// cette vue ne fait que le montrer.
///
/// Les pages sans matière ne s'affichent pas : pas de page « chronos » sans course sur route, pas
/// de page « disciplines » pour qui n'en pratique qu'une. Un bilan ne montre jamais un zéro qu'il
/// aurait pu taire.
struct TonAnneeView: View {
    let bilan: BilanDeLAnnee
    /// L'année est-elle finie ? Sinon, la couverture dit « jusqu'ici ».
    let enCours: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var image: Image?
    @State private var rendu: Int?

    init(bilan: BilanDeLAnnee, enCours: Bool, pageDeDepart: Int = 0) {
        self.bilan = bilan
        self.enCours = enCours
        _page = State(initialValue: min(max(0, pageDeDepart), PageDuBilan.genres(pour: bilan).count - 1))
    }

    private var pages: [PageDuBilan.Genre] { PageDuBilan.genres(pour: bilan) }

    var body: some View {
        VStack(spacing: 0) {
            barre
            TabView(selection: $page) {
                ForEach(Array(pages.enumerated()), id: \.offset) { rang, genre in
                    PageDuBilan(bilan: bilan, genre: genre, enCours: enCours, pourLImage: false)
                        .padding(.horizontal, HZTonAnnee.margeDePage)
                        .tag(rang)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            points
                .padding(.bottom, HZEspace.groupe)
        }
        .background(HZCouleur.noir.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onChange(of: page) { _, _ in image = nil }
        .task(id: page) { rendre() }
    }

    private var barre: some View {
        HStack {
            HZBoutonRond(dessin: .fermer, nom: String(localized: "Fermer"), diametre: .outil,
                         fond: HZCouleur.surfaceSombre) { dismiss() }
            Spacer(minLength: 0)
            if let image {
                ShareLink(item: image,
                          message: Text(verbatim: Liens.appStore(campagne: "annee").absoluteString),
                          preview: SharePreview(String(localized: "Ton année \(String(bilan.annee))"), image: image)) {
                    HZIcone(dessin: .partager, cote: HZTonAnnee.coteDuPartage, couleur: HZCouleur.blanc)
                        .frame(width: HZDiametre.outil.rawValue, height: HZDiametre.outil.rawValue)
                        .background(HZCouleur.surfaceSombre, in: Circle())
                        .frame(minWidth: HZBoutonRond.zoneTactile, minHeight: HZBoutonRond.zoneTactile)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Partager cette page"))
            }
        }
        .padding(.horizontal, HZEspace.marge)
        .padding(.top, HZTonAnnee.sousLaBarre)
    }

    private var points: some View {
        HStack(spacing: HZTonAnnee.entreLesPoints) {
            ForEach(pages.indices, id: \.self) { rang in
                Capsule()
                    .fill(rang == page ? HZCouleur.blanc : HZCouleur.pointEteint)
                    .frame(width: rang == page ? HZTonAnnee.pointDePageActif : HZTonAnnee.pointDePage,
                           height: HZTonAnnee.pointDePage)
            }
        }
        .accessibilityHidden(true)
    }

    /// L'image de la page affichée, rendue à part au format d'une story.
    private func rendre() {
        guard pages.indices.contains(page) else { return }
        let carte = PageDuBilan(bilan: bilan, genre: pages[page], enCours: enCours, pourLImage: true)
            .padding(HZTonAnnee.margeDeLImage)
            .frame(width: HZTonAnnee.largeurDeLImage, height: HZTonAnnee.hauteurDeLImage)
            .background(HZCouleur.noir)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: carte)
        renderer.scale = HZResume.echelleDeRendu
        image = renderer.uiImage.map { Image(uiImage: $0) }
    }
}

/// Une page du bilan : sur l'écran, ou dans l'image partagée (avec la marque en pied).
struct PageDuBilan: View {
    enum Genre: Equatable {
        case couverture, volume, regularite, chronos, disciplines, profil
    }

    let bilan: BilanDeLAnnee
    let genre: Genre
    let enCours: Bool
    let pourLImage: Bool

    static func genres(pour bilan: BilanDeLAnnee) -> [Genre] {
        var g: [Genre] = [.couverture, .volume, .regularite]
        if !bilan.meilleursDeLAnnee.isEmpty { g.append(.chronos) }
        if bilan.parts.count > 1 { g.append(.disciplines) }
        g.append(.profil)
        return g
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            contenu
            Spacer(minLength: 0)
            if pourLImage { marque.padding(.top, HZTonAnnee.avantLaMarque) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundStyle(HZCouleur.blanc)
    }

    @ViewBuilder private var contenu: some View {
        switch genre {
        case .couverture: couverture
        case .volume: volume
        case .regularite: regularite
        case .chronos: chronos
        case .disciplines: disciplines
        case .profil: profil
        }
    }

    private var annee: String { String(bilan.annee) }

    // MARK: Les pages

    private var couverture: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(enCours ? String(localized: "Ton année jusqu'ici") : String(localized: "Ton année"))
                .hzTexte(.c20, .gras)
                .foregroundStyle(HZCouleur.secondaireSurSombre)
            Text(verbatim: annee)
                .hzAffichage(.total)
                .hzVedette()
                .lineLimit(1)
                .minimumScaleFactor(HZTonAnnee.reductionDuGrandNombre)
                .padding(.leading, -HZTonAnnee.debordDuGrandNombre)
            grandChiffre(String(format: "%.0f", locale: Locale.current, bilan.km),
                         libelle: Pluriel.choisir(Int(bilan.km.rounded()), String(localized: "kilomètre"),
                                                  String(localized: "kilomètres")))
                .padding(.top, HZTonAnnee.entreLesChiffres)
            Text(Pluriel.choisir(bilan.sorties, String(localized: "\(bilan.sorties) sortie"),
                                 String(localized: "\(bilan.sorties) sorties"))
                 + " · " + TimeFormat.duree(bilan.secondes))
                .hzTexte(.c20, .gras)
                .padding(.top, HZTonAnnee.sousLeGrandNombre)
        }
    }

    private var volume: some View {
        VStack(alignment: .leading, spacing: HZTonAnnee.entreLesChiffres) {
            titre(String(localized: "Le volume"))
            chiffre(TimeFormat.duree(bilan.secondes), libelle: String(localized: "en mouvement"))
            chiffre(String(bilan.joursActifs),
                    libelle: Pluriel.choisir(bilan.joursActifs, String(localized: "jour actif"),
                                             String(localized: "jours actifs")))
            if bilan.denivele > 0 {
                chiffre("\(bilan.denivele) m", libelle: phraseDuDenivele)
            }
            chiffre(String(format: "%.1f", locale: Locale.current, bilan.plusLongueKm) + " km",
                    libelle: String(localized: "ta plus longue sortie, le \(bilan.plusLongueDate.formatted(.dateTime.day().month(.wide)))"))
        }
    }

    private var phraseDuDenivele: String {
        let fois = bilan.denivele / HZTonAnnee.tourEiffelEnMetres
        guard fois >= 1 else { return String(localized: "de dénivelé positif") }
        return String(localized: "de dénivelé, la tour Eiffel \(fois) fois")
    }

    private var regularite: some View {
        VStack(alignment: .leading, spacing: HZTonAnnee.entreLesChiffres) {
            titre(String(localized: "La régularité"))
            chiffre(String(bilan.semainesDAffilee),
                    libelle: Pluriel.choisir(bilan.semainesDAffilee, String(localized: "semaine active d'affilée, au plus"),
                                             String(localized: "semaines actives d'affilée, au plus")))
            chiffre(nomDuMois(bilan.moisLePlusFort).capitalized,
                    libelle: String(localized: "ton mois le plus fort, \(Int(bilan.kmDuMoisLePlusFort.rounded())) km"))
            chiffre(String(format: "%.0f", locale: Locale.current, bilan.kmDeLaSemaineLaPlusForte) + " km",
                    libelle: String(localized: "ta plus grosse semaine, celle du \(bilan.semaineLaPlusForte.formatted(.dateTime.day().month(.wide)))"))
            Text(String(localized: "Tu sors surtout \(bilan.moment.libelle)."))
                .hzParagraphe(.c20, .gras, interligne: HZBandeauDuCoach.interligne)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var chronos: some View {
        VStack(alignment: .leading, spacing: HZTonAnnee.entreLesChiffres) {
            titre(String(localized: "Les chronos"))
            if bilan.recordsBattus > 0 {
                chiffre(String(bilan.recordsBattus),
                        libelle: Pluriel.choisir(bilan.recordsBattus, String(localized: "record battu"),
                                                 String(localized: "records battus")))
            }
            VStack(alignment: .leading, spacing: HZTonAnnee.sousLeGrandNombre) {
                ForEach(DistanceDEffort.allCases.filter { bilan.meilleursDeLAnnee[$0] != nil }) { distance in
                    if let record = bilan.meilleursDeLAnnee[distance] {
                        HStack(alignment: .firstTextBaseline) {
                            Text(distance.libelle)
                                .hzTexte(.c20, .gras)
                                .foregroundStyle(HZCouleur.secondaireSurSombre)
                            Spacer(minLength: HZEspace.entreTuiles)
                            Text(PaceModel.formatDuration(record.secondes))
                                .hzAffichage(.chiffreDeLigne)
                        }
                    }
                }
            }
        }
    }

    private var disciplines: some View {
        VStack(alignment: .leading, spacing: HZTonAnnee.entreLesChiffres) {
            titre(String(localized: "Tes disciplines"))
            ForEach(bilan.parts, id: \.discipline) { part in
                chiffre(String(format: "%.0f", locale: Locale.current, part.km) + " km",
                        libelle: part.discipline.title + " · "
                            + Pluriel.choisir(part.sorties, String(localized: "\(part.sorties) sortie"),
                                              String(localized: "\(part.sorties) sorties")))
            }
        }
    }

    private var profil: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(String(localized: "Ton profil \(annee)"))
                .hzTexte(.c20, .gras)
                .foregroundStyle(HZCouleur.secondaireSurSombre)
            Text(bilan.profil.titre)
                .hzAffichage(.titreDePage)
                .hzVedette()
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, HZTonAnnee.sousLeGrandNombre)
            Text(bilan.phraseDuProfil)
                .hzParagraphe(.c20, .gras, interligne: HZBandeauDuCoach.interligne)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, HZTonAnnee.entreLesChiffres)
            if let evolution = bilan.evolutionEnPourcent {
                let avant = String(bilan.annee - 1)
                // Le signe et le « % » hors de la phrase traduite : un « % » littéral dans une
                // chaîne interpolée devient « %% » dans la clé du catalogue, piège à traduction.
                let ecart = (evolution >= 0 ? "+" : "") + "\(evolution) %"
                Text(String(localized: "\(ecart) de kilomètres par rapport à \(avant)."))
                    .hzParagraphe(.c17, .semi, interligne: HZBandeauDuCoach.interligne)
                    .foregroundStyle(HZCouleur.secondaireSurSombre)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, HZTonAnnee.entreLesChiffres)
            }
        }
    }

    // MARK: Les pièces

    private func titre(_ texte: String) -> some View {
        Text(texte)
            .hzTexte(.c20, .gras)
            .foregroundStyle(HZCouleur.secondaireSurSombre)
    }

    private func grandChiffre(_ valeur: String, libelle: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: valeur)
                .hzAffichage(.resume)
                .lineLimit(1)
                .minimumScaleFactor(HZTonAnnee.reductionDuGrandNombre)
            Text(libelle).hzTexte(.c20, .gras)
        }
    }

    private func chiffre(_ valeur: String, libelle: String) -> some View {
        VStack(alignment: .leading, spacing: HZTonAnnee.sousLeLibelle) {
            Text(verbatim: valeur)
                .hzAffichage(.chiffre)
                .lineLimit(1)
                .minimumScaleFactor(HZTonAnnee.reductionDuGrandNombre)
            Text(libelle)
                .hzParagraphe(.c15, .semi, interligne: HZBandeauDuCoach.interligne)
                .foregroundStyle(HZCouleur.secondaireSurSombre)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var marque: some View {
        HStack(spacing: HZEspace.entrePilules) {
            HZIcone(dessin: .marque, cote: HZTonAnnee.coteDeLaMarque, couleur: HZCouleur.blanc)
            MotDeMarque(tuile: HZTonAnnee.coteDeLaMarque).foregroundStyle(HZCouleur.blanc)
        }
    }

    private func nomDuMois(_ mois: Int) -> String {
        let symboles = Calendar.current.standaloneMonthSymbols
        return symboles.indices.contains(mois - 1) ? symboles[mois - 1] : ""
    }
}
