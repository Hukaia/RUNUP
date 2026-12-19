import SwiftData
import SwiftUI

/// Sur l'accueil : l'affiche de la course en petit, où elle en est, et un toucher pour la voir en
/// grand et la partager. Voir `AfficheDeLaCourse`.
///
/// Une vue à part pour une raison : ses sorties se lisent DEPUIS LE DÉBUT DU PROGRAMME, et une
/// requête SwiftData prend sa borne à la construction. L'accueil, lui, ne lit que six semaines.
struct CarteDeLAfficheDeLaCourse: View {
    @Environment(AppState.self) private var appState
    @Query private var sorties: [RunRecord]
    @State private var ouverte = false

    init(debut: Date) {
        let borne = Calendar.current.startOfDay(for: AfficheDeLaCourse.debutCompte(debut) ?? debut)
        _sorties = Query(filter: #Predicate<RunRecord> { $0.date >= borne }, sort: \RunRecord.date)
    }

    private var etat: AfficheDeLaCourse.Etat? {
        AfficheDeLaCourse.etat(appState.profile, sorties: sorties, maintenant: Demonstration.maintenant)
    }

    var body: some View {
        if let etat {
            VStack(alignment: .leading, spacing: 0) {
                HZTitreDeSection(titre: String(localized: "Ton affiche"))
                Button {
                    Haptics.selection()
                    ouverte = true
                } label: {
                    carte(etat)
                }
                .buttonStyle(HZStyleDAppui())
                .padding(.top, HZEspace.sousUnTitre)
            }
            .padding(.top, HZEspace.entreSections)
            .sheet(isPresented: $ouverte) {
                AfficheDeLaCourseFeuille(etat: etat).hzFeuille(detents: [.large])
            }
            #if DEBUG
            // `--feuille=affiche` : la feuille s'ouvre d'elle-même, pour la photographier. Elle
            // n'a pas d'état dans `AppState` (elle naît ici), donc c'est la carte qui l'ouvre.
            .onAppear {
                if CaptureSeed.feuilleDemandee == "affiche" { ouverte = true }
            }
            #endif
        }
    }

    private func carte(_ etat: AfficheDeLaCourse.Etat) -> some View {
        let suivis = AfficheDeLaCourse.suivis(etat.jours)
        return HStack(alignment: .center, spacing: HZEspace.groupe) {
            AfficheAReduire(rayon: HZAffiche.rayonDansLaCollection) { AfficheDeLaCourseVue(etat) }
                .frame(width: HZAffiche.largeurSurLAccueil)
            VStack(alignment: .leading, spacing: HZAffiche.entreLeTitreEtLaLigne) {
                Text(etat.nom)
                    .hzTexte(.c17, .gras)
                    .foregroundStyle(HZCouleur.encre)
                Text(String(localized: "\(suivis) jours sur \(etat.jours.count)"))
                    .hzTexte(.c15, .semi)
                    .foregroundStyle(HZCouleur.encre)
                Text(etat.temps == nil
                     ? String(localized: "Chaque jour de plan suivi pose une case. Le jour J, ton affiche est complète.")
                     : String(localized: "Ton affiche de finisher t'attend."))
                    .hzParagraphe(.c13, .medium, interligne: HZBandeauDuCoach.interligne)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HZChevron()
        }
        .padding(HZEspace.groupe)
        .background(HZCouleur.surfaceClaire, in: RoundedRectangle(cornerRadius: HZRayon.groupe, style: .circular))
        .accessibilityElement(children: .combine)
        .accessibilityHint(String(localized: "Ouvre ton affiche en grand, pour la partager."))
    }
}

/// L'affiche de la course en grand, et de quoi la partager.
struct AfficheDeLaCourseFeuille: View {
    let etat: AfficheDeLaCourse.Etat
    @State private var image: Image?
    @State private var renduRate = false

    var body: some View {
        HZFeuilleModale(titre: String(localized: "Ton affiche")) {
            contenu
        }
    }

    private var contenu: some View {
        VStack(spacing: HZEspace.groupe) {
            AfficheAReduire { AfficheDeLaCourseVue(etat) }
                .frame(maxWidth: HZAffiche.largeurDansLaFeuille)
            if let image {
                ShareLink(item: image, preview: SharePreview(etat.nom, image: image)) {
                    HStack(spacing: HZEspace.entrePilules) {
                        HZIcone(dessin: .partager, cote: HZResume.cotePartage, couleur: HZCouleur.blanc)
                        Text(String(localized: "Partager mon affiche")).hzTexte(.c16, .gras).foregroundStyle(HZCouleur.blanc)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: HZHauteurDeBouton.grande.rawValue)
                    .background(HZCouleur.aplat, in: Capsule())
                    .contentShape(Capsule())
                }
            } else if renduRate {
                Text(String(localized: "L'image n'a pas pu être préparée. Ferme et rouvre l'affiche pour réessayer."))
                    .hzTexte(.c14, .medium)
                    .foregroundStyle(HZCouleur.secondaireSurClair)
            } else {
                ProgressView()
            }
        }
        .padding(HZEspace.marge)
        .task { rendre() }
    }

    private func rendre() {
        let renderer = ImageRenderer(content: AfficheDeLaCourseVue(etat).environment(\.colorScheme, .light))
        renderer.scale = HZResume.echelleDeRendu
        guard let ui = renderer.uiImage else {
            renduRate = true
            return
        }
        image = Image(uiImage: ui)
    }
}

extension AfficheDeLaCourseVue {
    init(_ etat: AfficheDeLaCourse.Etat) {
        self.init(nom: etat.nom, date: etat.date, etiquette: etat.etiquette, jours: etat.jours, temps: etat.temps)
    }
}

extension AfficheDeLaCourse {
    /// Le début du programme que l'affiche compte : celui du profil, sauf dans la démonstration
    /// des captures, où il remonte avec les seize sorties. Voir `CaptureSeed.debutDeLAffiche`.
    static func debutCompte(_ debut: Date?) -> Date? {
        #if DEBUG
        if let demonstration = CaptureSeed.debutDeLAffiche { return demonstration }
        #endif
        return debut
    }

    /// L'affiche du programme en cours, lue sur le profil et les sorties.
    @MainActor
    static func etat(_ profil: UserProfile, sorties: [RunRecord], maintenant: Date) -> Etat? {
        etat(objectif: profil.goalId, dateDeCourse: profil.raceDate, debut: debutCompte(profil.programStartDate),
             joursDeCourse: profil.runningDays, nomDeLaDistance: profil.raceDistanceLabel,
             distanceKm: profil.effectiveRaceDistanceKm,
             formatTriathlon: profil.triathlonFormat.flatMap(TriathlonFormat.init(rawValue:)),
             activites: sorties.map { (date: $0.date, distanceKm: $0.distanceKm, dureeSecondes: $0.durationSeconds) },
             maintenant: maintenant)
    }
}
