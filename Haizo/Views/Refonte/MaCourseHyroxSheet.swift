import SwiftUI

/// MA COURSE HYROX (28 décembre 2026) : la saisie des temps officiels d'une épreuve. Voir
/// `ResultatHyrox` pour ce qui est saisi et pourquoi on ne va pas le chercher sur le site de HYROX.
///
/// Chaque champ est facultatif. Un champ illisible (« 4:72 », « 432 ») bloque l'enregistrement et le
/// dit : enregistrer en silence un temps faux, ou l'ignorer sans un mot, ferait une analyse fausse.
struct MaCourseHyroxSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var courses: [String] = Array(repeating: "", count: ResultatHyrox.segments)
    @State private var stations: [String] = Array(repeating: "", count: ResultatHyrox.segments)
    @State private var roxzone: String = ""

    private var champs: [String] { courses + stations + [roxzone] }
    private var illisibles: Int { champs.filter { !$0.isEmpty && ResultatHyrox.lire($0) == nil }.count }
    private var resultat: ResultatHyrox {
        ResultatHyrox(date: .now,
                      courses: courses.map { ResultatHyrox.lire($0) ?? 0 },
                      stations: stations.map { ResultatHyrox.lire($0) ?? 0 },
                      roxzone: ResultatHyrox.lire(roxzone) ?? 0)
    }

    var body: some View {
        HZFeuilleModale(titre: String(localized: "Ma course HYROX")) {
            ScrollView {
                VStack(alignment: .leading, spacing: HZEspace.entreSections) {
                    Text("Recopie tes temps de la page de résultats, en minutes:secondes (4:32). Ceux que tu n'as pas, laisse-les vides.")
                        .hzParagraphe(.c14, .medium, interligne: HZBandeauDuCoach.interligne)
                        .foregroundStyle(HZCouleur.secondaireSurClair)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: HZEspace.entreTuiles) {
                        HZTitreDeSection(titre: String(localized: "Les courses"))
                        ForEach(0..<ResultatHyrox.segments, id: \.self) { i in
                            HZChampDeTexte(titre: String(localized: "Course \(i + 1)"), invite: "4:32",
                                           texte: $courses[i], clavier: .numbersAndPunctuation, majuscules: .never)
                        }
                    }
                    VStack(alignment: .leading, spacing: HZEspace.entreTuiles) {
                        HZTitreDeSection(titre: String(localized: "Les stations"))
                        ForEach(ProgrammeHyrox.Station.allCases, id: \.rawValue) { station in
                            HZChampDeTexte(titre: station.nom, invite: "5:10",
                                           texte: $stations[station.rawValue], clavier: .numbersAndPunctuation,
                                           majuscules: .never)
                        }
                    }
                    HZChampDeTexte(titre: String(localized: "Roxzone, en tout"), invite: "7:16",
                                   texte: $roxzone, clavier: .numbersAndPunctuation, majuscules: .never)
                    if illisibles > 0 {
                        Text(String(localized: "Un temps ne se lit pas : écris-le en minutes:secondes, par exemple 4:32."))
                            .hzTexte(.c14, .semi)
                            .foregroundStyle(HZCouleur.encre)
                    }
                }
                .padding(.horizontal, HZEspace.marge)
                .padding(.top, HZEspace.entreCommandes)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) { enregistrer }
        .onAppear(perform: preremplir)
    }

    private var enregistrer: some View {
        let valide = illisibles == 0 && !resultat.estVide
        return HZBoutonPilule(libelle: String(localized: "Enregistrer"), etendu: true) {
            let r = resultat
            let profil = appState.profile
            profil.resultatHyrox = r
            // CE QUE LE PLAN EN FAIT, comme après une séance suivie au chrono (`AjustementHyrox`) :
            // les circuits des semaines qui viennent incluent la station la plus en retard.
            let analyse = AnalyseHyrox.pour(r, division: profil.hyroxDivision.flatMap(HyroxDivision.init(rawValue:)),
                                            objectifSecondes: ChronoHyrox.objectif(du: profil))
            // Une correction des temps qui désigne la même station ne relance pas la fenêtre de
            // trois semaines, et n'écrase pas une consigne posée depuis par une séance au chrono.
            let nouveau = analyse.ajustement(semaine: profil.weekNumber)
            if nouveau.station != profil.ajustementHyrox?.station { profil.ajustementHyrox = nouveau }
            appState.toast(String(localized: "Ta course est enregistrée"))
            dismiss()
        }
        .opacity(valide ? HZHub.opaciteNormale : HZHub.opaciteEteinte)
        .disabled(!valide)
        .padding(.horizontal, HZEspace.marge)
        .padding(.top, HZEspace.entreCommandes)
        .padding(.bottom, HZHub.basDeFeuille)
        .background(HZCouleur.feuille)
    }

    /// La saisie précédente, pour la corriger plutôt que tout retaper.
    private func preremplir() {
        guard let r = appState.profile.resultatHyrox else { return }
        func texte(_ s: Int) -> String { s > 0 ? TimeFormat.horloge(Double(s)) : "" }
        courses = r.courses.map(texte)
        stations = r.stations.map(texte)
        roxzone = texte(r.roxzone)
    }
}

/// L'ANALYSE D'UNE ÉPREUVE, sur la page de l'objectif : le temps saisi, les trois plus grosses
/// pertes face aux cibles, et ce que le plan en fait quand il en fait quelque chose.
struct CarteMaCourseHyrox: View {
    let analyse: AnalyseHyrox
    /// La cible vient-elle de son objectif ? Sinon, de la médiane de sa division.
    let objectif: Bool
    /// Le plan renforce-t-il vraiment la station en retard dans les semaines qui viennent ? Relue des
    /// semaines plus tard, la phrase serait périmée : la page la tait alors.
    let promettre: Bool

    var body: some View {
        HZPlaque {
            HStack(alignment: .firstTextBaseline) {
                Text("Ma course HYROX")
                    .hzTexte(.c15, .gras)
                    .foregroundStyle(HZCouleur.encre)
                Spacer(minLength: 0)
                Text(verbatim: TimeFormat.horloge(Double(analyse.total)))
                    .hzAffichage(.mesure)
                    .foregroundStyle(HZCouleur.encre)
                    .lineLimit(1)
            }
            Text(objectif ? String(localized: "Comparée aux temps de ton objectif.")
                          : String(localized: "Comparée aux temps médians de ta division."))
                .hzTexte(.c13, .semi)
                .foregroundStyle(HZCouleur.secondaireSurClair)
            if analyse.pertes.isEmpty {
                Text("Aucun segment n'a coûté plus de dix secondes à sa cible.")
                    .hzParagraphe(.c14, .medium, interligne: HZBandeauDuCoach.interligne)
                    .foregroundStyle(HZCouleur.encre)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(Array(analyse.pertes.enumerated()), id: \.offset) { _, perte in
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: perte.libelle)
                            .hzTexte(.c14, .medium)
                            .foregroundStyle(HZCouleur.encre)
                        Spacer(minLength: 0)
                        Text(verbatim: BilanHyrox.ecartLisible(perte.secondes))
                            .hzTexte(.c14, .gras, tabulaire: true)
                            .foregroundStyle(HZCouleur.encre)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if promettre, let station = analyse.stationEnRetard {
                Text(String(localized: "Tes circuits de stations des trois semaines qui viennent incluent \(station.nom)."))
                    .hzParagraphe(.c14, .medium, interligne: HZBandeauDuCoach.interligne)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
