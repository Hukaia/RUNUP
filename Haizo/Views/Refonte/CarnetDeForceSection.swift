import SwiftUI

/// LE CARNET D'UNE SÉANCE DE FORCE, dans la feuille « Séance déjà faite » (28 décembre 2026).
///
/// Les exercices prévus par le programme arrivent remplis : leurs séries, leurs répétitions, et la
/// charge proposée (celle de la dernière fois, plus 2,5 kg si tout avait été fait). On ne corrige
/// que ce qui a différé. Pour une séance libre ou un jour de repos, la liste part vide et
/// « Ajouter un exercice » ouvre le catalogue. La règle est dans `CarnetDeForce`.
struct CarnetDeForceSection: View {
    /// Une ligne d'exercice, telle qu'elle se saisit.
    struct Ligne: Identifiable, Equatable {
        let id = UUID()
        let exercice: ExerciceDeForce
        var series: [Saisie]
        /// Ce que le programme visait, pour la proposition de charge suivante. 0 sans objectif.
        let objectif: Int
    }

    struct Saisie: Identifiable, Equatable {
        let id = UUID()
        var quantite: Int
        var charge: String
    }

    @Binding var lignes: [Ligne]
    /// Les séances déjà notées, pour « la dernière fois ».
    let precedentes: [(date: Date, series: [SerieFaite])]
    let aujourdhui: Date

    var body: some View {
        VStack(alignment: .leading, spacing: HZEspace.groupe) {
            HZTitreDeSection(titre: String(localized: "Ton carnet"))
            if lignes.isEmpty {
                Text(String(localized: "Ajoute les exercices que tu as faits : séries, répétitions et charges, pour retrouver ta progression la prochaine fois."))
                    .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach($lignes) { $ligne in
                carte($ligne)
            }
            Menu {
                ForEach(CarnetDeForce.tous) { exercice in
                    Button(exercice.nom) { ajouter(exercice) }
                }
            } label: {
                Text(String(localized: "Ajouter un exercice"))
                    .hzTexte(.c15, .gras)
                    .foregroundStyle(HZCouleur.encre)
                    .padding(.horizontal, HZEspace.groupe)
                    .frame(minHeight: HZBoutonRond.zoneTactile)
                    .background(HZCouleur.surfaceClaire, in: Capsule())
            }
        }
    }

    private func carte(_ ligne: Binding<Ligne>) -> some View {
        VStack(alignment: .leading, spacing: HZEspace.entreTuiles) {
            HStack(alignment: .firstTextBaseline) {
                Text(ligne.wrappedValue.exercice.nom)
                    .hzTexte(.c17, .gras)
                    .foregroundStyle(HZCouleur.encre)
                Spacer(minLength: HZEspace.entreTuiles)
                Button {
                    lignes.removeAll { $0.id == ligne.wrappedValue.id }
                } label: {
                    Text(String(localized: "Retirer"))
                        .hzTexte(.c13, .semi)
                        .foregroundStyle(HZCouleur.secondaireSurClair)
                        .frame(minHeight: HZBoutonRond.zoneTactile)
                }
                .buttonStyle(.plain)
            }
            if let rappel = rappel(ligne.wrappedValue.exercice) {
                Text(rappel)
                    .hzTexte(.c13, .medium)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
            }
            ForEach(ligne.series) { $serie in
                let rang = ligne.wrappedValue.series.firstIndex { $0.id == serie.id } ?? 0
                rangee(rang: rang, serie: $serie, exercice: ligne.wrappedValue.exercice)
            }
            HStack(spacing: HZEspace.entreTuiles) {
                petitBouton(String(localized: "Ajouter une série")) {
                    let derniere = ligne.wrappedValue.series.last
                    ligne.wrappedValue.series.append(Saisie(quantite: derniere?.quantite ?? ligne.wrappedValue.objectif,
                                                            charge: derniere?.charge ?? ""))
                }
                if ligne.wrappedValue.series.count > 1 {
                    petitBouton(String(localized: "Retirer la dernière")) {
                        ligne.wrappedValue.series.removeLast()
                    }
                }
            }
        }
        .padding(HZEspace.groupe)
        .background(HZCouleur.surfaceClaire, in: RoundedRectangle(cornerRadius: HZRayon.bandeau, style: .circular))
    }

    private func rangee(rang: Int, serie: Binding<Saisie>, exercice: ExerciceDeForce) -> some View {
        HStack(spacing: HZEspace.entreTuiles) {
            Text(String(localized: "Série \(rang + 1)"))
                .hzTexte(.c14, .semi)
                .foregroundStyle(HZCouleur.secondaireSurClair)
                .frame(minWidth: HZCarnet.largeurDuRang, alignment: .leading)
            HZCompteur(valeur: Self.quantiteEcrite(serie.wrappedValue.quantite, unite: exercice.unite),
                       nomDuMoins: String(localized: "Moins"), nomDuPlus: String(localized: "Plus"),
                       moins: { serie.wrappedValue.quantite = max(0, serie.wrappedValue.quantite - Self.pas(exercice.unite)) },
                       plus: { serie.wrappedValue.quantite += Self.pas(exercice.unite) })
            Spacer(minLength: 0)
            if exercice.avecCharge {
                HStack(spacing: HZEspace.entrePilules) {
                    TextField(String(localized: "Charge"), text: serie.charge)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .hzTexte(.c17, .gras, tabulaire: true)
                        .foregroundStyle(HZCouleur.encre)
                        .frame(width: HZCarnet.largeurDeLaCharge)
                        .padding(.vertical, HZCarnet.margeDeLaCharge)
                        .padding(.horizontal, HZCarnet.margeDeLaCharge)
                        .background(HZCouleur.feuille, in: RoundedRectangle(cornerRadius: HZCarnet.rayonDeLaCharge, style: .continuous))
                        .accessibilityLabel(String(localized: "Charge de la série \(rang + 1), en kilos"))
                    Text(verbatim: "kg")
                        .hzTexte(.c14, .semi)
                        .foregroundStyle(HZCouleur.secondaireSurClair)
                }
            }
        }
    }

    private func petitBouton(_ libelle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(libelle)
                .hzTexte(.c13, .gras)
                .foregroundStyle(HZCouleur.encre)
                .padding(.horizontal, HZEspace.tuile)
                .frame(minHeight: HZBoutonRond.zoneTactile)
                .background(HZCouleur.feuille, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func ajouter(_ exercice: ExerciceDeForce) {
        let objectif = Self.objectifParDefaut(exercice.unite)
        let charge = CarnetDeForce.chargeProposee(exercice, objectif: objectif, seances: precedentes, avant: aujourdhui)
        lignes.append(Ligne(exercice: exercice,
                            series: (0..<HZCarnet.seriesParDefaut).map { _ in
                                Saisie(quantite: objectif, charge: Self.chargeEcrite(charge)) },
                            objectif: objectif))
    }

    /// « La dernière fois : 4 × 8 à 40 kg », ou le détail série par série quand elles différaient.
    private func rappel(_ exercice: ExerciceDeForce) -> String? {
        guard let series = CarnetDeForce.derniereFois(exercice, seances: precedentes, avant: aujourdhui) else { return nil }
        let quantites = Set(series.map(\.quantite))
        let charges = Set(series.compactMap(\.chargeKg))
        let charge = charges.max().map { " " + String(localized: "à \(Self.chargeEcrite($0)) kg") } ?? ""
        if quantites.count == 1, let q = quantites.first {
            return String(localized: "La dernière fois : \(series.count) × \(Self.quantiteEcrite(q, unite: exercice.unite))") + charge
        }
        let detail = series.map { Self.quantiteEcrite($0.quantite, unite: exercice.unite) }.joined(separator: ", ")
        return String(localized: "La dernière fois : \(detail)") + charge
    }

    // MARK: Les écritures

    static func quantiteEcrite(_ q: Int, unite: ExerciceDeForce.Unite) -> String {
        switch unite {
        case .repetitions: return "\(q)"
        case .repetitionsParCote: return String(localized: "\(q) / côté")
        case .secondes: return "\(q) s"
        case .metres: return "\(q) m"
        }
    }

    static func chargeEcrite(_ kg: Double?) -> String {
        guard let kg, kg > 0 else { return "" }
        return kg.rounded() == kg ? String(Int(kg)) : String(format: "%.1f", locale: Locale.current, kg)
    }

    static func pas(_ unite: ExerciceDeForce.Unite) -> Int { unite.pas }

    static func objectifParDefaut(_ unite: ExerciceDeForce.Unite) -> Int { unite.objectifParDefaut }

    /// Une charge tapée « 42,5 » ou « 42.5 ». Nil pour un champ vide ou illisible.
    static func lireCharge(_ texte: String) -> Double? {
        let t = texte.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let v = Double(t), v > 0, v <= HZCarnet.chargeMaximale else { return nil }
        return v
    }

    /// Les lignes du carnet, prêtes à enregistrer : les séries à zéro sont des séries non faites.
    static func seriesFaites(_ lignes: [Ligne]) -> [SerieFaite] {
        lignes.flatMap { ligne in
            ligne.series.filter { $0.quantite > 0 }.map {
                SerieFaite(exercice: ligne.exercice.id, quantite: $0.quantite,
                           chargeKg: ligne.exercice.avecCharge ? lireCharge($0.charge) : nil)
            }
        }
    }

    /// Les lignes de départ : ce que la séance prévoit, la charge proposée déjà écrite.
    static func lignesPrevues(pour kind: SessionKind?, phase: PhaseHyrox,
                              precedentes: [(date: Date, series: [SerieFaite])], aujourdhui: Date) -> [Ligne] {
        CarnetDeForce.prevus(pour: kind, phase: phase).map { prevu in
            let charge = CarnetDeForce.chargeProposee(prevu.exercice, objectif: prevu.quantite,
                                                      seances: precedentes, avant: aujourdhui)
            return Ligne(exercice: prevu.exercice,
                         series: (0..<prevu.series).map { _ in
                             Saisie(quantite: prevu.quantite, charge: chargeEcrite(charge)) },
                         objectif: prevu.quantite)
        }
    }
}
