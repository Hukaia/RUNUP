#if DEBUG
import Foundation
import SwiftData

/// L'état de démonstration des captures de l'App Store.
///
/// # POURQUOI CE FICHIER EXISTE
///
/// Une capture d'écran de la fiche App Store doit montrer une app PLEINE : un plan, un
/// historique, des records, une série en cours. Un simulateur fraîchement lancé montre
/// l'inscription, et un vrai téléphone montre la vie de quelqu'un — donc son prénom, ses
/// kilomètres, son club et ses amis. Les six captures publiées ne peuvent être ni l'un ni
/// l'autre.
///
/// Elles étaient donc prises à la main, sur un appareil, une par une, dans trois langues : dix-huit
/// captures à refaire à chaque changement d'accent, de police ou de mise en page. En pratique ça
/// veut dire qu'on ne les refait pas — les six en ligne dataient du 30 août, portaient l'ancien
/// rose, et seules quatre des six existaient, en français seulement.
///
/// # CE QU'IL GARANTIT
///
/// L'état est posé par le VRAI chemin d'inscription (`AdaptivePlanEngine.applyOnboarding`), pas
/// par quarante affectations à la main. C'est ce qui le rend honnête : une capture montre un état
/// dans lequel l'app peut réellement se trouver, et si le moteur change, la capture change avec
/// lui au lieu de continuer à montrer une mise en page qui n'existe plus.
///
/// Les dates sont ancrées sur `maintenant` et non figées : une capture prise dans six mois doit
/// montrer une course À VENIR, pas une course passée dont le plan serait terminé.
///
/// # IL N'EXISTE PAS EN PRODUCTION
///
/// Tout le fichier est sous `#if DEBUG`. Les tests d'interface tournent sur une construction de
/// débogage ; la construction envoyée à l'App Store ne contient pas une ligne de ce qui suit, donc
/// aucun drapeau de lancement ne peut y réveiller un faux profil.
enum CaptureSeed {

    /// Le drapeau qui déclenche tout. Lu une seule fois, au lancement.
    static let drapeau = "--captures"

    /// L'écran à montrer, passé en `--ecran=stats`. Sans lui, l'accueil.
    static let prefixeEcran = "--ecran="

    static var demande: Bool {
        ProcessInfo.processInfo.arguments.contains(drapeau)
    }

    /// LE « MAINTENANT » DE LA DÉMONSTRATION : LE DERNIER DIMANCHE, 18 HEURES.
    ///
    /// # LE DÉFAUT : LA VITRINE ÉTAIT VIDE DEUX JOURS SUR SEPT
    ///
    /// `historique` pose ses seize sorties en JOURS EN ARRIÈRE — 2, 4, 6, 9… — à partir de
    /// l'horloge réelle. Ce que la semaine en cours contient dépend donc du jour où la campagne
    /// tourne, et personne ne le choisit. Calculé sur la vraie table :
    ///
    ///     lundi, mardi        0,0 / 24 km   aucune sortie, barre grise, pas de pastille d'écart
    ///     mercredi, jeudi     8,1 / 24 km   une sortie
    ///     vendredi, samedi   14,1 / 24 km   deux sorties
    ///     dimanche           28,3 / 24 km   trois sorties, et la pastille « ▼ 1,2 km »
    ///
    /// Deux jours sur sept, la fiche App Store montre donc une app qui paraît VIDE — et la
    /// campagne 212 l'a fait, un lundi. C'est la même famille de défaut que le tracé GPS
    /// photographié à moitié dessiné : le minutage décide de ce qu'Apple reçoit.
    ///
    /// # POURQUOI LE DIMANCHE, ET PAS UN AUTRE JOUR
    ///
    /// Parce que c'est l'image qui est DÉJÀ sur la fiche et que Charlotte a validée : la
    /// campagne 210 tournait un dimanche. Changer ce que la vitrine raconte — une semaine
    /// bouclée plutôt qu'une semaine en cours — serait une décision de direction artistique.
    /// Celle-ci n'en est pas une : elle rend constant ce qui était tiré au sort.
    ///
    /// # POURQUOI L'HEURE AUSSI
    ///
    /// `historique` choisit l'heure d'une sortie selon son type, et `poseDUneActiviteDuJour`
    /// borne l'activité du club au matin même. Une campagne lancée à 23 h et une autre à 7 h ne
    /// rendraient pas les mêmes écrans. Dix-huit heures laisse la journée derrière elle.
    ///
    /// # ET POURQUOI « LE DERNIER », PAS « CELUI DE CETTE SEMAINE »
    ///
    /// Un dimanche à venir serait dans le FUTUR, et la démonstration montrerait des sorties pas
    /// encore courues. On prend donc le dernier instant qui satisfait la règle et qui est passé.
    /// # ET POURQUOI LE CALCUL VIT AILLEURS DEPUIS LE 16 NOVEMBRE
    ///
    /// Il est descendu dans `Demonstration`, parce que la graine n'est pas la seule à en avoir
    /// besoin : l'ÉCRAN aussi doit croire qu'on est ce dimanche-là, sinon il demande au calendrier
    /// réel ce que contient « cette semaine » et répond « rien » un lundi. La campagne 214 l'a
    /// montré noir sur blanc — fiche à « 0,0 / 24 km » avec la graine pourtant figée.
    ///
    /// Ce nom reste parce qu'il dit à quoi l'instant sert ICI : la date des seize sorties.
    static func maintenantDeLaDemonstration(_ horloge: Date = .now,
                                            calendrier: Calendar = .current) -> Date {
        Demonstration.instantFige(horloge, calendrier: calendrier)
    }

    /// LE DÉBUT DU PROGRAMME, TEL QUE LE COMPTE L'AFFICHE DE LA COURSE.
    ///
    /// L'inscription de démonstration pose `programStartDate` à l'heure RÉELLE de la prise de vue,
    /// alors que la scène se joue le dimanche précédent (`Demonstration.instantFige`). Le
    /// programme commençait donc après « aujourd'hui », et l'affiche de la course sortait vide :
    /// « 0 jours sur 37 », relevé sur la campagne du 19 décembre 2026.
    ///
    /// Les seize sorties remontent à six semaines. L'affiche compte donc depuis le lundi de cette
    /// semaine-là, et montre ce que verrait quelqu'un qui a couru ces seize sorties dans son plan :
    /// des cases pleines, et un trou les semaines où une séance a manqué.
    ///
    /// Seule l'affiche lit cette date. Déplacer `programStartDate` lui-même ferait passer le
    /// moteur du plan par cinq semaines sautées d'un coup, et il redescendrait d'un palier.
    static var debutDeLAffiche: Date? {
        guard demande else { return nil }
        let calendrier = Calendar.current
        return calendrier.date(byAdding: .day, value: -41,
                               to: calendrier.startOfDay(for: maintenantDeLaDemonstration()))
    }

    /// `--rendezvous` : ouvrir le rendez-vous du dimanche. La démonstration se joue un dimanche à
    /// 18 h : c'est donc la semaine qui vient qui s'affiche. Voir `RendezVousView`.
    static var rendezVousDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--rendezvous")
    }

    /// `--annee=N` : ouvrir « Ton année » depuis les Stats, sur sa page N (0 pour la couverture).
    /// Voir `TonAnneeView`.
    static var pageDeLAnneeDemandee: Int? {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--annee=") }
            .flatMap { Int($0.dropFirst("--annee=".count)) }
    }

    /// `--strava=ouvert` : la connexion à Strava proposée (le bouton officiel dans les Réglages).
    /// `--strava=connecte` : connectée et autorisée à envoyer, et la dernière sortie déjà partie (le
    /// lien « View on Strava » du résumé). Pour le dossier d'examen que Strava demande : une capture
    /// de chaque endroit où Strava apparaît dans l'app. Sans le drapeau, pas de section Strava.
    static var etatStravaDemande: EtatStrava? {
        let valeur = ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--strava=") }
            .map { String($0.dropFirst("--strava=".count)) }
        switch valeur {
        case "ouvert": return EtatStrava(connecte: false, peutEnvoyer: false, ouverte: true)
        case "connecte": return EtatStrava(connecte: true, peutEnvoyer: true, ouverte: true)
        default: return nil
        }
    }
    /// L'activité Strava de la sortie « déjà partie » : un identifiant quelconque, que le lien ne
    /// suivra jamais (une capture ne touche pas l'écran).
    static let activiteStravaDeDemonstration = 1

    /// `--sans-itineraire` : personne n'a publié d'itinéraire autour d'elle, le cas le plus courant
    /// hors des grandes villes. « Pour toi » ouvre alors sur la carte « Créer une boucle ».
    static var sansItineraire: Bool {
        ProcessInfo.processInfo.arguments.contains("--sans-itineraire")
    }

    /// `--carnet` : deux séances de force notées dans la semaine (voir `CarnetDeForce`), pour
    /// photographier la carte des muscles des Stats et le rappel « La dernière fois » du carnet.
    /// Un drapeau à part : la série de la fiche App Store ne doit pas changer d'historique.
    static var carnetDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--carnet")
    }

    /// Deux séances de force de la semaine de démonstration : la force des jambes il y a deux
    /// jours, la prise et le dos il y a quatre.
    static func seancesDeForce(maintenant: Date) -> [RunRecord] {
        func seance(ilYA jours: Int, kind: SessionKind, minutes: Int, series: [SerieFaite]) -> RunRecord {
            let r = RunRecord(date: maintenant.addingTimeInterval(-Double(jours) * 86_400 - 3_600),
                              title: kind.rawValue, distanceKm: 0, durationSeconds: minutes * 60, avgPace: "—",
                              avgHeartRate: 0, kcal: 320, sessionKind: kind)
            r.series = series
            return r
        }
        func s(_ id: String, _ q: Int, _ kg: Double? = nil, fois: Int) -> [SerieFaite] {
            Array(repeating: SerieFaite(exercice: id, quantite: q, chargeKg: kg), count: fois)
        }
        return [
            seance(ilYA: 2, kind: .hyroxForceJambes, minutes: 50,
                   series: s("squat", 8, 40, fois: 4) + s("souleve_roumain", 8, 50, fois: 3) + s("fentes", 8, 12, fois: 3)
                       + s("developpe", 10, 30, fois: 3) + s("tirage", 10, 16, fois: 3) + s("gainage", 45, fois: 3)),
            seance(ilYA: 4, kind: .hyroxGripDosGainage, minutes: 35,
                   series: s("suspensions", 30, fois: 4) + s("port_de_charges", 40, 24, fois: 4) + s("tirage", 10, 16, fois: 3)),
        ]
    }

    /// `--deroule` : dans le rendez-vous, la séance clé déroulée.
    static var derouleDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--deroule")
    }

    /// `--film` : on FILME, on ne photographie pas.
    ///
    /// Le drapeau est posé sur le film et non sur les photos, et le sens compte. Les deux tournent
    /// en mode démonstration ; seul le film a besoin que les animations jouent. Si quelqu'un
    /// ajoute un film et oublie de le déclarer, ça se voit en regardant le film. S'il ajoute une
    /// capture et oublie de la déclarer, le non-déterminisme revient EN SILENCE — et c'est
    /// exactement ce qui s'est produit : voir `Demonstration.animationsFigees`.
    static var filmDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--film")
    }

    /// Le profil à ouvrir par-dessus l'écran, passé en `--profil=2`.
    ///
    /// Séparé de `--ecran=` parce qu'une page de profil n'est PAS un `AppScreen` : elle se
    /// présente au-dessus de n'importe lequel (voir `ContentRouterView`). Les deux arguments se
    /// combinent donc au lieu de se concurrencer.
    /// `--courses` : ouvrir l'écran des courses dans l'onglet social.
    /// LE THÈME CLAIR, DEMANDÉ DE L'EXTÉRIEUR.
    ///
    /// Le harnais ne photographiait que le sombre, parce que c'est le défaut du profil de
    /// démonstration et que personne ne l'avait jamais contredit. Conséquence : la moitié des
    /// thèmes de l'app n'a jamais été regardée autrement que sur un téléphone, et c'est
    /// précisément en clair qu'ont été signalés les deux défauts les plus durs — les cartes qui
    /// disparaissent dans leur fond, la vignette d'habillage qui mentait sur sa teinte.
    ///
    /// Juger un fond sans le voir, c'est ce qui a coûté ici deux corrections fausses au même
    /// en-tête de fil. Un drapeau et une passe de plus valent moins cher.
    static var modeClairDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--clair")
    }

    static var coursesDemandees: Bool {
        ProcessInfo.processInfo.arguments.contains("--courses")
    }

    /// `--amis` : ouvrir le hub du Club sur ses amis.
    static var amisDemandes: Bool {
        ProcessInfo.processInfo.arguments.contains("--amis")
    }

    /// `--itineraires` : ouvrir le hub du Club sur la carte des itinéraires.
    static var itinerairesDemandes: Bool {
        ProcessInfo.processInfo.arguments.contains("--itineraires")
    }

    /// `--course` : ouvrir la page d'une course par-dessus l'écran.
    static var courseDemandee: Bool {
        ProcessInfo.processInfo.arguments.contains("--course")
    }

    /// `--sortie` : ouvrir la page d'une sortie par-dessus l'écran. Comme `--profil=`, elle se
    /// présente au-dessus de n'importe lequel ; l'identifiant est celui de la graine.
    static var sortieDemandee: Bool {
        ProcessInfo.processInfo.arguments.contains("--sortie")
    }

    /// `--inscription` : ne RIEN poser, pour photographier l'inscription.
    ///
    /// Les trois écrans les plus décisifs de l'app n'avaient jamais été photographiés — et ce sont
    /// ceux qu'on ne revoit jamais soi-même : l'inscription, parce qu'on ne s'inscrit qu'une fois,
    /// le mur d'abonnement, parce qu'on est abonné, et l'écran de course, parce qu'on le regarde
    /// en courant. Une page qu'on ne photographie pas est une page qu'on juge de mémoire, et c'est
    /// déjà écrit trois fois dans ce dépôt.
    ///
    /// Celui-ci est le seul des trois à ne pas demander un drapeau DE PLUS mais un drapeau DE
    /// MOINS : `UserProfile.onboarded` vaut `false` à la création, donc il suffit de ne pas poser
    /// la graine pour que `HaizoApp` ouvre sur `OnboardingContainerView`. Le mode démonstration
    /// reste allumé — c'est lui qui coupe le réseau et Santé.
    static var inscriptionDemandee: Bool {
        ProcessInfo.processInfo.arguments.contains("--inscription")
    }

    /// `--paywall` : présenter le mur d'abonnement par-dessus l'écran.
    ///
    /// Il n'est pas un `AppScreen` — c'est une feuille plein écran posée à la racine — donc il se
    /// demande à part, comme `--profil=`.
    static var paywallDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--paywall")
    }

    /// `--reglages` : ouvrir la feuille des réglages, pour photographier ce qu'elle porte.
    ///
    /// MÊME RAISON QUE LE PAYWALL — ce n'est pas un `AppScreen`, c'est une feuille présentée
    /// depuis le profil, donc le harnais ne sait pas l'atteindre en demandant un écran.
    ///
    /// Ce qu'elle cache, mesuré le 13 novembre : la ligne de phase du cycle, qui venait de
    /// recevoir sa teinte et sa surface, n'apparaissait sur AUCUNE des cent quarante-sept images
    /// de la campagne. Elle est à deux niveaux de profondeur — profil, puis réglages, puis plus
    /// de réglages — et aucune capture ne descendait si bas. Une fonctionnalité qu'on ne
    /// photographie pas est une fonctionnalité qu'on juge de mémoire.
    static var reglagesDemandes: Bool {
        ProcessInfo.processInfo.arguments.contains("--reglages")
    }

    /// `--reglages-plus` : descendre encore d'un cran, jusqu'à `MoreSettingsView`.
    ///
    /// `--reglages` ouvrait la feuille des réglages, et la capture du 13 novembre a montré
    /// qu'elle ne suffisait pas : le bloc du cycle n'est pas DANS cette feuille, il est derrière
    /// sa ligne « Plus de réglages ». Le commentaire ci-dessus le disait déjà — « profil, puis
    /// réglages, puis plus de réglages » — et je n'avais ouvert que les deux premiers.
    ///
    /// Zéro pixel de `#F6EAE5` et zéro de `#80462E` sur l'image obtenue : la mesure, pas
    /// l'impression.
    ///
    /// Depuis, elle est photographiée et son encre est juste : l'image espagnole du 14 novembre
    /// contient 6 315 pixels exactement `#80462E`. Deux images françaises avaient dit le
    /// contraire, et c'étaient les images qui étaient fausses, pas le jeton — voir `test29Cycle`.
    static var plusDeReglagesDemandes: Bool {
        ProcessInfo.processInfo.arguments.contains("--reglages-plus")
    }

    /// `--cycle` : poser la vue sur le bloc du cycle, sans compter de gestes.
    ///
    /// Trois glissements l'atteignaient en espagnol, le dépassaient en français et en anglais —
    /// vérifié sur la campagne du 14 novembre, où la même capture a donné trois résultats. Les
    /// quatre cartes qui le précèdent sont plus courtes dans ces deux langues, donc le même geste
    /// va plus loin. Une fonctionnalité dont l'unique image dépend de la longueur des textes qui
    /// la précèdent n'est pas photographiée, elle est tirée au sort.
    static var cycleDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--cycle")
    }

    /// `--libre` : poser le profil en MODE COURSE LIBRE, pour photographier l'accueil sans
    /// programme.
    ///
    /// Charlotte, le 15 novembre : « maintenant l'accueil fait vide lorsqu'il n'y a pas de
    /// programme en cours ». Elle a raison de le demander, et personne ne pouvait répondre : cet
    /// état n'était photographié nulle part. Toutes les captures de l'accueil montrent un
    /// programme actif, et c'est la carte du programme qui porte la moitié de la hauteur de
    /// l'écran — sans elle, il ne reste que le ruban des sept jours.
    ///
    /// `.freerun` est un état stable : `refreshProgramForCurrentDate` ne fait que reconstruire
    /// la bande de la semaine et s'arrête là. Le poser dans la graine ne force donc rien que
    /// l'app ne tienne d'elle-même.
    static var libreDemandee: Bool {
        ProcessInfo.processInfo.arguments.contains("--libre")
    }

    /// `--verrouille` : montrer l'app telle que la voit qui n'a pas souscrit.
    ///
    /// C'est le dernier écran que personne n'avait jamais vu, et il ne pouvait PAS être
    /// photographié : `SubscriptionService.unlocks` ouvre tout en démonstration. Voir
    /// `Demonstration.verrouille`, où la raison est écrite au long.
    ///
    /// CAPTURE DE DIAGNOSTIC UNIQUEMENT. Les six images de la fiche ne posent pas ce drapeau —
    /// elles doivent montrer le produit, pas son verrou.
    static var verrouDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--verrouille")
    }

    /// `--planche=3` : montrer une page de la planche de la refonte à la place de l'app.
    ///
    /// La refonte du 17 novembre commence par ses jetons et ses composants de base, et ils
    /// doivent être APPROUVÉS sur une capture avant qu'un seul écran soit refait. La planche est
    /// cette capture : six pages, dont quatre remontent un morceau du canvas avec les seuls
    /// composants. Voir `PlancheView`.
    ///
    /// `nil` quand le drapeau est absent — c'est-à-dire toujours, hors de la chaîne de capture.
    static var plancheDemandee: Int? {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--planche=") }
            .flatMap { Int($0.dropFirst("--planche=".count)) }
    }

    /// `--seance` : ouvrir la feuille de la séance du jour.
    ///
    /// C'est l'écran qu'on ouvre AVANT de courir — le détail de la séance, son découpage en
    /// échauffement, bloc et retour au calme, ses allures cibles. Il n'apparaissait sur AUCUNE
    /// image de la campagne : « sortie » photographie la page d'une course PASSÉE, pas celle-ci.
    /// Un écran qu'on ne photographie pas est un écran qu'on juge de mémoire.
    ///
    /// Il n'y a rien à choisir : la feuille lit `profile.todaySession`, donc elle montre la
    /// séance du jour de démonstration. Ce qu'elle montre suit donc le jour de la campagne —
    /// une sortie longue un dimanche, trois lignes de repos un jour de repos. Les deux sont des
    /// états réels de l'app, et c'est la même dépendance au jour que l'accueil, qui n'a jamais
    /// posé de problème. Ce n'est PAS le cas du bloc du cycle, où un seul et même écran était
    /// tantôt atteint tantôt manqué selon la langue : là, deux états différents alternent, et
    /// chacun vaut d'être vu.
    static var seanceDemandee: Bool {
        ProcessInfo.processInfo.arguments.contains("--seance")
    }

    /// `--hyrox=<type de séance>` : un profil qui prépare un HYROX, et la séance du jour posée sur ce type.
    ///
    /// `semaine` ne pose que l'objectif (division Hommes, quatorze semaines devant) : le plan montre
    /// alors la vraie semaine HYROX que le moteur génère. Toute autre valeur est la valeur brute d'un
    /// `SessionKind` (`hyrox_station_sled_push`, `hyrox_force_jambes`…) et pose en plus CETTE séance
    /// aujourd'hui, pour photographier sa fiche avec `--seance`. `--phase=<phase>` et `--palier=<n>` la
    /// posent à ce moment du programme (premier palier du bloc de base sinon).
    ///
    /// Jamais lu hors de la démonstration : ce drapeau n'existe que dans le chemin `--captures`.
    static var hyroxDemande: String? {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--hyrox=") }
            .map { String($0.dropFirst("--hyrox=".count)) }
    }

    static var phaseHyroxDemandee: PhaseHyrox {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--phase=") }
            .flatMap { PhaseHyrox(rawValue: String($0.dropFirst("--phase=".count))) } ?? .base
    }

    /// La séance HYROX demandée, pour photographier sa fiche avec `--seance`.
    ///
    /// La semaine du plan n'est PAS touchée (`check_entrees.py` l'interdit : une séance écrite à la main
    /// dans la semaine est effacée par la prochaine génération).
    /// La séance demandée, construite sans toucher au profil : la feuille de séance la lit à la place de
    /// `todaySession` quand `--hyrox=<kind>` est passé (voir `SessionDetailSheet.session`). Le moteur
    /// recalcule `todaySession` depuis la semaine, tard et à plusieurs endroits : la reposer dans le
    /// profil, comme la première version, était perdu d'avance, et la capture montrait la course
    /// compromise du dimanche sous cinq noms de fichier différents.
    static var seanceHyroxDemandee: WorkoutSession? {
        guard let brut = hyroxDemande, brut != "semaine", let kind = SessionKind(rawValue: brut) else { return nil }
        let phase = phaseHyroxDemandee
        let palier = palierHyroxDemande
        // LA DURÉE EST CELLE DU PROGRAMME, calculée comme le moteur la calcule : la première version
        // écrivait « 40 minutes » en dur, et la capture ne prouvait donc rien de la durée affichée.
        if let station = ProgrammeHyrox.Station.pour(kind) {
            return WorkoutSession(
                title: brut, subtitle: "",
                durationMinutes: station.format(phase: phase, palier: palier).dureeMinutes,
                pace: phase.estFacile ? "6:20" : "5:45", zone: phase.estFacile ? "Z2-3" : "Z3-4",
                adjustment: nil, kind: kind, role: .speed, phaseHyrox: phase, palierHyrox: palier
            )
        }
        switch kind {
        case .hyroxIntervalles:
            let reps = ProgrammeHyrox.repetitionsDesIntervalles(phase: phase, palier: palier)
            return WorkoutSession(
                title: "Fractionné \(reps) × 1 km", subtitle: "",
                durationMinutes: ProgrammeHyrox.dureeDesIntervalles(phase: phase, palier: palier),
                pace: "5:05", zone: "Z3", adjustment: nil, kind: kind,
                intervals: IntervalStructure(reps: reps, repMeters: 1000,
                                             recoveryMeters: ProgrammeHyrox.recuperationDesIntervallesM),
                role: .speed, phaseHyrox: phase, palierHyrox: palier
            )
        case .hyroxCourseCompromise, .hyroxSimulation:
            let c = ProgrammeHyrox.courseCompromise(phase: phase, palier: palier,
                                                    simulation: kind == .hyroxSimulation)
            return WorkoutSession(
                title: "Course compromise \(c.tours) × 1 km", subtitle: "",
                durationMinutes: c.dureeMinutes,
                pace: c.allure == .facile ? "6:20" : "5:45", zone: c.allure == .facile ? "Z2-3" : "Z3-4",
                adjustment: nil, kind: kind,
                intervals: IntervalStructure(reps: c.tours, repMeters: 1000, recoveryMeters: nil),
                role: .longRun, phaseHyrox: phase, palierHyrox: palier
            )
        case .hyroxCircuitStations, .hyroxForceEtStations:
            let duree = kind == .hyroxCircuitStations
                ? ProgrammeHyrox.circuit(phase: phase, palier: palier).dureeMinutes
                : ProgrammeHyrox.dureeDeForceEtStations(phase: phase, palier: palier)
            return WorkoutSession(
                title: brut, subtitle: "", durationMinutes: duree,
                pace: phase.estFacile ? "6:20" : "5:45", zone: phase.estFacile ? "Z2-3" : "Z3-4",
                adjustment: nil, kind: kind, role: .speed, phaseHyrox: phase, palierHyrox: palier
            )
        default:
            return WorkoutSession(
                title: brut, subtitle: "",
                durationMinutes: ProgrammeHyrox.TravailComplementaire.pour(kind)?.dureeMinutes ?? 35,
                pace: "—", zone: "Technique",
                adjustment: nil, kind: kind, role: .easy, phaseHyrox: phase, palierHyrox: palier
            )
        }
    }

    /// `--palier=<n>` : le palier de la séance HYROX demandée dans sa phase (0 sans le drapeau).
    static var palierHyroxDemande: Int {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--palier=") }
            .flatMap { Int($0.dropFirst("--palier=".count)) } ?? 0
    }

    /// `--feuille=<nom>` : ouvrir une feuille que l'état de l'app suffit à présenter, pour la photographier.
    ///
    /// Un seul drapeau pour toutes celles qui n'ont rien à choisir : `deplacer`, `journal`,
    /// `programme`, `notifications`, `objectif`. Les feuilles de la refonte sont toutes les mêmes
    /// (rayon, poignée, titre, bouton de fermeture) : une capture de chacune montre que c'est vrai.
    static var feuilleDemandee: String? {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--feuille=") }
            .map { String($0.dropFirst("--feuille=".count)) }
    }

    /// `--encours` : démarrer une course, pour photographier l'écran de course.
    ///
    /// ET IL N'Y AURA PAS DE DISTANCE DESSUS, C'EST ATTENDU. Le simulateur n'a pas de signal GPS,
    /// donc `LocationService` n'accroche jamais : la capture montre 0,00 km et le bandeau
    /// « Recherche du signal GPS… ». C'est précisément l'état des premières secondes de chaque
    /// vraie course, et c'est tout ce qu'on vient vérifier ici — la disposition, le panneau de
    /// mesures, les commandes, la place de la bulle du coach, et le bandeau lui-même. Attendre
    /// d'avoir un GPS simulé pour photographier cet écran reviendrait à ne jamais le photographier.
    /// `--resume` : poser, comme dernière sortie, la plus récente de la graine, pour photographier le
    /// résumé. Sans lui, l'écran n'a rien à montrer et revient aussitôt à l'accueil : la dernière sortie
    /// n'existe qu'à la fin d'une vraie course.
    static var resumeDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--resume")
    }

    /// `--resume=hyrox` : poser comme dernière sortie une course compromise suivie au chrono, pour
    /// photographier son bilan d'arrivée (`RecapView.carteHyrox`).
    static var resumeHyroxDemande: Bool {
        ProcessInfo.processInfo.arguments.contains("--resume=hyrox")
    }

    /// Une course compromise de cinq tours, telle que le chrono l'enregistre : un bon départ, des
    /// transitions qui dérapent et un sled pull en retard, pour que la carte montre tout ce qu'elle
    /// sait dire. Datée d'une heure avant le « maintenant » de la démonstration : sa promesse
    /// (« la semaine prochaine… ») s'affiche.
    static func releveHyrox(maintenant: Date) -> RunRecord {
        let releve = AdaptivePlanEngine.buildRunRecord(
            title: String(localized: String.LocalizationValue(SessionKind.hyroxCourseCompromise.titleKey)),
            elapsedSeconds: 3_469, distanceKm: 5.3, kcal: 610, avgHeartRate: 162, elevationGainM: 0,
            sessionKind: .hyroxCourseCompromise
        )
        // Une heure avant le « maintenant » de la démonstration : dans sa semaine, et pas dans le futur.
        releve.date = maintenant.addingTimeInterval(-3_600)
        releve.debriefedAt = releve.date
        typealias S = ProgrammeHyrox.Station
        func e(_ g: ChronoHyrox.Genre, _ s: S?, _ secondes: Int, _ cible: Int) -> TempsDEtape {
            TempsDEtape(genre: g, station: s?.rawValue,
                        libelle: g == .course ? "" : (g == .roxzone ? String(localized: "Roxzone") : (s?.nom ?? "")),
                        secondes: secondes, cibleSecondes: cible, faite: true)
        }
        var etapes: [TempsDEtape] = []
        let tours: [(S, Int, Int, Int, Int, Int)] = [
            (.skiErg, 322, 345, 88, 194, 201), (.sledPush, 326, 345, 121, 151, 142),
            (.sledPull, 358, 345, 104, 281, 233), (.burpeeBroadJumps, 351, 345, 79, 232, 236),
            (.rameur, 349, 345, 70, 208, 207),
        ]
        for (rang, t) in tours.enumerated() {
            var course = e(.course, nil, t.1, t.2)
            course.libelle = String(localized: "Course \(rang + 1)")
            etapes += [course, e(.roxzone, t.0, t.3, 52), e(.station, t.0, t.4, t.5)]
        }
        releve.etapesHyrox = etapes
        return releve
    }

    static var courseEnCoursDemandee: Bool {
        ProcessInfo.processInfo.arguments.contains("--encours")
    }

    /// `--onglet=apercu|classement|activite` : l'onglet du Club à montrer.
    ///
    /// La démonstration ouvre le Club sur son fil, parce que c'est le seul des trois onglets
    /// qu'un club inventé remplit vraiment. Les deux autres ne se photographiaient donc jamais —
    /// et une page qu'on ne photographie pas est une page qu'on juge de mémoire.
    static var ongletDuClub: String? {
        ProcessInfo.processInfo.arguments
            .first(where: { $0.hasPrefix("--onglet=") })
            .map { String($0.dropFirst("--onglet=".count)) }
    }

    static var profilDemande: String? {
        ProcessInfo.processInfo.arguments
            .first(where: { $0.hasPrefix("--profil=") })
            .map { String($0.dropFirst("--profil=".count)) }
    }

    static var ecranDemande: AppScreen? {
        guard let brut = ProcessInfo.processInfo.arguments
            .first(where: { $0.hasPrefix(prefixeEcran) })?
            .dropFirst(prefixeEcran.count) else { return nil }
        return AppScreen(rawValue: String(brut))
    }

    /// VIDER SANS POSER, ET C'EST LE DRAPEAU `--inscription` QUI EN A BESOIN.
    ///
    /// Le stock SwiftData SURVIT d'un lancement à l'autre dans le même simulateur — c'est écrit
    /// juste en dessous, et c'est la raison pour laquelle `poser` commence par vider. Sauter
    /// `poser` pour photographier l'inscription ne suffisait donc pas : les dix-huit tests qui
    /// tournent avant avaient déjà écrit un profil complet, et la capture nommée « inscription »
    /// montrait l'écran d'accueil de Charlotte.
    ///
    /// Je ne l'ai su qu'en REGARDANT l'image. Le test passait, le drapeau était lu, le fichier
    /// était écrit — et il montrait l'inverse de ce qu'il annonçait.
    @MainActor
    static func viderLeStock(dans contexte: ModelContext) {
        // ON VIDE EN ALLANT CHERCHER, PAS EN LOT (voir `poser`).
        vider(UserProfile.self, dans: contexte)
        vider(RunRecord.self, dans: contexte)
        vider(ChatMessage.self, dans: contexte)
        vider(Shoe.self, dans: contexte)
        try? contexte.save()
    }

    /// Pose l'état, dans un contexte neuf, et rend le profil.
    ///
    /// Le contexte est VIDÉ d'abord : un simulateur réutilisé d'une langue à l'autre garderait
    /// sinon les relevés du tour précédent, et la capture des statistiques montrerait le double
    /// du kilométrage à chaque passage.
    @MainActor
    @discardableResult
    static func poser(dans contexte: ModelContext, maintenant: Date = .now) -> UserProfile {
        // ON VIDE EN ALLANT CHERCHER, PAS EN LOT.
        //
        // `ModelContext.delete(model:)` supprime tout d'un type en une fois, et c'était la
        // première écriture. Elle fait un effacement par lot, dont le contexte en mémoire n'a
        // pas forcément connaissance tout de suite — et l'app plantait au lancement sous ce
        // drapeau, deux séries de suite, sans que rien d'autre n'ait changé.
        //
        // Récupérer puis supprimer un par un est l'API ordinaire, celle que le reste de l'app
        // emploie partout. Le coût est nul : il y a un profil, une poignée de messages et
        // seize relevés.
        //
        // Les messages aussi, et c'est nécessaire depuis que le simulateur n'est plus effacé
        // entre deux langues : sans ça, six lancements par langue empileraient dix-huit fois la
        // même conversation.
        viderLeStock(dans: contexte)

        let profil = UserProfile(name: "Nina")
        profil.lastName = "Moreau"
        contexte.insert(profil)
        // Posé AVANT `applyOnboarding` sans que l'ordre importe : `AppState` recopie ce champ
        // dans `ThemeStore` au moment où il charge le profil, donc bien après.
        profil.isLightMode = modeClairDemande
        AdaptivePlanEngine.applyOnboarding(resultat(maintenant: maintenant, hyrox: hyroxDemande != nil), to: profil)

        // LE MODE COURSE LIBRE, QUAND ON LE DEMANDE.
        //
        // Posé APRÈS l'inscription : `applyOnboarding` termine en `.active`, donc l'écrire avant
        // ne servirait à rien. `refreshProgramForCurrentDate` est appelée tout de suite pour que
        // la bande de la semaine soit celle de la course libre et non celle d'un programme qui
        // vient d'être annulé. Voir `CaptureSeed.libreDemandee`.
        if libreDemandee {
            profil.programPhase = .freerun
            AdaptivePlanEngine.refreshProgramForCurrentDate(profil)
        }

        // Les chiffres du jour. Ils ne viennent pas d'Apple Santé ici — personne n'a marché dans
        // un simulateur — donc ils sont posés directement, aux valeurs d'une vraie journée
        // ordinaire : les anneaux de « Ta journée » doivent être bien remplis sans l'être tous.
        // LA DATE DE REMISE À ZÉRO, D'ABORD — sinon les trois lignes qui suivent ne valent rien.
        //
        // `refreshProgramForCurrentDate`, appelée dès que la scène devient active, passe par
        // `resetDailyGoalsIfNewDay` : si `lastDailyResetDay` n'est pas aujourd'hui, elle remet
        // `runValue`, `stepsToday` et `activeCaloriesToday` à zéro. C'est exactement ce qui est
        // arrivé — l'accroche « Trois objectifs par jour » surmontait trois zéros, et l'anneau
        // de l'accueil affichait 0/3 sur un profil qui venait de poser 9 240 pas.
        profil.lastDailyResetDay = Calendar.current.startOfDay(for: maintenant)
        profil.runValue = 8.4
        // Deux anneaux pleins et un presque : une journée qui respire, et qui laisse voir à quoi
        // sert l'écran. Trois anneaux pleins ne montrent plus l'écart entre fait et à faire.
        profil.stepsToday = 9_240
        profil.activeCaloriesToday = 612
        profil.streak = 23
        profil.xp = 4_180
        profil.completedDebriefsCount = 37
        profil.bilans = bilansDeDemonstration(maintenant: maintenant)
        if rendezVousDemande {
            tenirLaSemaine(profil)
        }

        for releve in historique(maintenant: maintenant) {
            contexte.insert(releve)
        }
        if carnetDemande {
            for releve in seancesDeForce(maintenant: maintenant) {
                contexte.insert(releve)
            }
        }
        for message in conversation(maintenant: maintenant) {
            contexte.insert(message)
        }
        // DEUX PAIRES, pour que l'écran des chaussures montre une ligne qui avance et une qui touche à
        // sa fin : une base sans paire ne photographie que son état vide.
        let usee = Shoe(name: "Pegasus 41", startDistanceKm: 600, alertThresholdKm: 700)
        let neuve = Shoe(name: "Novablast 4", startDistanceKm: 60, alertThresholdKm: 700)
        contexte.insert(usee)
        contexte.insert(neuve)
        profil.defaultShoeID = usee.id
        try? contexte.save()
        return profil
    }

    /// LA SEMAINE QUI SE TERMINE, TENUE, POUR LE RENDEZ-VOUS DU DIMANCHE.
    ///
    /// Relevé sur la capture du 20 décembre 2026 : le coach y disait « Moins de la moitié des
    /// séances faites cette semaine : je garde le même niveau, sans monter. » Ce n'était pas un
    /// défaut du rendez-vous, c'était la graine : aucune séance de la semaine en cours n'était
    /// cochée (les seize sorties sont insérées dans l'historique, pas validées dans le plan),
    /// donc le bilan valait 0 sur N, partout et toujours. Et le profil, deux écrans plus loin,
    /// annonçait « 4 semaines tenues d'affilée ».
    ///
    /// La scène est un dimanche soir après une semaine faite : chaque séance prévue de la semaine
    /// est cochée, sur le plan comme sur la bande, et chacune a été notée « facile ». Le moteur en
    /// tire lui-même « je monte d'un cran » : rien n'est écrit à sa place. Réservé à `--rendezvous`
    /// pour ne pas changer l'accueil des autres captures, qui montre une séance du jour à faire.
    static func tenirLaSemaine(_ profil: UserProfile) {
        let prevues = Set(profil.weekSessions.filter { jour in
            guard let seance = jour.session else { return false }
            return seance.kind != .rest && seance.durationMinutes > 0
        }.map(\.weekday))
        // Case par case, comme le moteur coche une séance faite : la semaine elle-même ne se
        // remplace qu'au moteur (`check_entrees.py`).
        for i in profil.weekSessions.indices where prevues.contains(profil.weekSessions[i].weekday) {
            profil.weekSessions[i].completed = true
        }
        profil.weekStrip = profil.weekStrip.map { jour in
            var coche = jour
            if prevues.contains(jour.weekday) { coche.state = .done }
            return coche
        }
        // 0 = « facile » sur l'échelle des débriefs : une moyenne sous 1,5 fait monter d'un palier.
        profil.weekRPECount = prevues.count
        profil.weekRPESum = 0
    }

    private static func vider<T: PersistentModel>(_ type: T.Type, dans contexte: ModelContext) {
        for objet in (try? contexte.fetch(FetchDescriptor<T>())) ?? [] {
            contexte.delete(objet)
        }
    }

    /// LE CLUB ET LE COACH NE PASSENT PAS PAR LE RÉSEAU, ET C'EST LE CŒUR DU PROBLÈME.
    ///
    /// Quatre des six écrans se peignent tout seuls dès que la base est remplie. Deux non : le
    /// coach est une conversation, le club est un fil. Sur un simulateur sans compte, ils
    /// montreraient un écran vide — ou pire, le message d'erreur réseau, ce qui ferait une jolie
    /// capture sur la fiche App Store.
    ///
    /// Le coach se règle par la base : ses messages sont des `ChatMessage` SwiftData.
    ///
    /// Le club, lui, vit dans un cache en mémoire sur `AppState`. On le remplit en DÉCODANT du
    /// JSON, pas en construisant les structures à la main. `ClubBoard` et `FeedItem` ne sont que
    /// `Decodable` : leur ajouter un initialiseur pour les besoins d'une capture ouvrirait une
    /// seconde façon de les fabriquer, qui pourrait diverger de ce que le serveur envoie
    /// vraiment. En passant par le décodeur, une capture ne peut montrer que ce que le contrat
    /// serveur permet — et si ce contrat change, ce JSON cesse de se décoder, ce qui est
    /// exactement le signal qu'on veut.
    @MainActor
    static func poserLeClub(dans etat: AppState, maintenant: Date = .now) {
        let decodeur = JSONDecoder()
        decodeur.dateDecodingStrategy = .iso8601
        let formateur = ISO8601DateFormatter()
        formateur.formatOptions = [.withInternetDateTime]

        func ilYA(_ heures: Int) -> String {
            formateur.string(from: maintenant.addingTimeInterval(-Double(heures) * 3600))
        }

        func ilYAJours(_ jours: Int) -> String { ilYA(jours * 24) }

        /// Voir `poseDUneActiviteDuJour` : le recul est raboté au début du jour, pour que
        /// « N sorties aujourd'hui » ne dépende pas de l'heure de la campagne.
        func ilYAAujourdHui(_ heures: Int) -> String {
            formateur.string(from: CaptureSeed.poseDUneActiviteDuJour(maintenant, ilYA: heures))
        }

        func dansDesJours(_ jours: Int) -> String { ilYA(-jours * 24) }

        /// LE DÉFI DU CLUB PORTAIT « OCTOBRE », ÉCRIT EN DUR.
        ///
        /// Les captures de la 3.3 ont été prises en novembre : la fiche App Store annonçait donc
        /// un défi d'octobre, avec six jours restants, à côté d'un historique daté de novembre.
        /// Un mois écrit en dur dans une donnée de démonstration est périmé le mois suivant, et
        /// personne ne pense à le relire — c'est le même défaut qu'une capture qui vieillit.
        ///
        /// Le mois vient donc du calendrier, dans la langue de la capture.
        let defiDuMois: String = {
            let mois = maintenant.formatted(.dateTime.month(.wide).locale(.current))
            return String(localized: "300 km ensemble en \(mois)")
        }()

        /// Une sortie de groupe À UNE HEURE RONDE, et pas « maintenant + 31 h ».
        ///
        /// Un décalage en heures depuis l'instant de la capture donne « DEMAIN · 13:01 » ou
        /// « VEN. · 06:01 » selon le moment où la machine a pris la photo : personne ne propose
        /// une sortie longue à 13:01, et c'est le genre de détail qui fait qu'une capture de
        /// l'App Store sent la donnée fabriquée. L'heure est donc posée, le jour calculé.
        func dans(_ jours: Int, a heure: Int, _ minute: Int = 0) -> String {
            var calendrier = Calendar(identifier: .gregorian)
            calendrier.timeZone = .current
            let jour = calendrier.date(byAdding: .day, value: jours, to: maintenant) ?? maintenant
            let pose = calendrier.date(bySettingHour: heure, minute: minute, second: 0, of: jour) ?? jour
            return formateur.string(from: pose)
        }

        // LES GROUPES D'ALLURE DE LA SÉANCE DE PISTE SONT DU TEXTE, ET ILS SONT AUSSI DES CLÉS.
        //
        // « VMA courte » et « VMA longue » nomment deux groupes et servent en même temps de clés
        // dans `paceCounts` : les traduire demande de le faire aux deux endroits à la fois, d'où
        // ces deux variables plutôt que quatre appels qui pourraient diverger.
        let vmaCourte = libre("VMA courte", en: "Short intervals", es: "Series cortas")
        let vmaLongue = libre("VMA longue", en: "Long intervals", es: "Series largas")

        let tableau = """
        {
          "club": { "id": "demo", "name": "Les Foulées du Canal", "memberCount": 18,
                    "isOpen": true, "isOwner": false, "city": "Paris 19e",
                    "description": "\(libre("On se retrouve au bassin de la Villette les mardis et les dimanches. Tous les rythmes, du premier 5 km au marathon.", en: "We meet at the Bassin de la Villette on Tuesdays and Sundays. Every pace welcome, from a first 5K to a marathon.", es: "Nos vemos en el Bassin de la Villette los martes y los domingos. Todos los ritmos, desde el primer 5K hasta el maratón."))" },
          "leaderboard": [
            { "id": "1", "name": "Nina", "lastName": "Moreau", "xp": 4180, "rank": 1, "isMe": true,
              "bio": "\(libre("Je cours le matin, avant que la ville se réveille.", en: "I run in the morning, before the city wakes up.", es: "Corro por la mañana, antes de que la ciudad se despierte."))", "joinedAt": "\(ilYAJours(214))",
              "activitiesCount": 16, "badgeKeys": ["firstRun", "tenRuns", "streak7", "distance50"] },
            { "id": "2", "name": "Inès", "lastName": "Lambert", "xp": 3940, "rank": 2, "isMe": false, "role": "owner",
              "joinedAt": "\(ilYAJours(301))", "activitiesCount": 14,
              "badgeKeys": ["firstRun", "tenRuns", "earlyRun"] },
            { "id": "3", "name": "Margaux", "lastName": "Hubert", "xp": 3610, "rank": 3, "isMe": false, "role": "organiser",
              "joinedAt": "\(ilYAJours(168))", "activitiesCount": 12,
              "badgeKeys": ["firstRun", "tenRuns", "interval3"] },
            { "id": "4", "name": "Sarah", "lastName": "Benali", "xp": 3180, "rank": 4, "isMe": false,
              "joinedAt": "\(ilYAJours(96))", "activitiesCount": 9,
              "badgeKeys": ["firstRun", "weekendWarrior"] },
            { "id": "5", "name": "Lina", "lastName": "Diallo", "xp": 2870, "rank": 5, "isMe": false,
              "joinedAt": "\(ilYAJours(41))", "activitiesCount": 6,
              "badgeKeys": ["firstRun"] }
          ],
          "weekly": [
            { "id": "3", "name": "Margaux", "lastName": "Hubert", "weekKm": 48.6, "rank": 1, "isMe": false,
              "targetKm": 52.0, "pctOfTarget": 93 },
            { "id": "2", "name": "Inès", "lastName": "Lambert", "weekKm": 41.2, "rank": 2, "isMe": false,
              "targetKm": 45.0, "pctOfTarget": 92 },
            { "id": "1", "name": "Nina", "lastName": "Moreau", "weekKm": 33.8, "rank": 3, "isMe": true,
              "targetKm": 32.0, "pctOfTarget": 106 },
            { "id": "4", "name": "Sarah", "lastName": "Benali", "weekKm": 22.4, "rank": 4, "isMe": false,
              "targetKm": 30.0, "pctOfTarget": 75 },
            { "id": "5", "name": "Lina", "lastName": "Diallo", "weekKm": 12.1, "rank": 5, "isMe": false }
          ],
          "weekStats": { "totalKm": 158.1, "activeMembers": 5 },
          "challenge": {
            "id": "d1", "title": "\(defiDuMois)",
            "targetKm": 300, "progressKm": 212.5, "endDate": "\(dansDesJours(6))"
          },
          "events": [
            { "id": "e1", "title": "\(titreSortieLongue)", "location": "Bassin de la Villette",
              "startsAt": "\(dans(1, a: 9, 30))", "going": 9, "goingByMe": true, "isMine": false,
              "repeatsWeekly": true, "paceGroups": ["4:30", "5:15", "6:00"],
              "myPaceGroup": "5:15", "paceCounts": { "4:30": 2, "5:15": 4, "6:00": 3 } },
            { "id": "e2", "title": "\(titreFractionnePiste)", "location": "Stade Jules-Ladoumègue",
              "startsAt": "\(dans(4, a: 19))", "going": 2, "goingByMe": false, "isMine": false,
              "repeatsWeekly": true, "paceGroups": ["\(vmaCourte)", "\(vmaLongue)"],
              "paceCounts": { "\(vmaCourte)": 1, "\(vmaLongue)": 1 } }
          ]
        }
        """
        // UNE SEULE DES TROIS SORTIES PORTE UN TRACÉ, ET C'EST VOLONTAIRE.
        //
        // L'accroche promet « ses sorties, ses routes » : il en faut au moins un, sinon le mot
        // « routes » ne correspond à rien de visible. Les trois en porter un serait faux dans
        // l'autre sens — une sortie sur tapis, une montre sans GPS, un tracé retiré après coup :
        // `ActivityFeedRow` sait afficher les deux formes de carte, et le fil d'un vrai club
        // mélange les deux.
        //
        // Le tracé est une boucle le long d'un canal, aller par une rive et retour par l'autre.
        // Sa boîte fait cinq kilomètres de côté, ce qui est la bonne échelle pour les 12,4 km
        // annoncés par la ligne au-dessus — un aller-retour, pas une ligne droite.
        //
        // IL VOYAGE EN PAIRES `[lat, lng]`, PAS EN OBJETS `{"lat":…, "lng":…}`.
        //
        // C'est la forme que la base stocke et que le serveur renvoie telle quelle, et
        // `FeedItem.init(from:)` décode un `[[Double]]`. Je l'avais écrit en objets : le
        // décodage du fil ENTIER tombait sur une erreur de type. Le `preconditionFailure`
        // ci-dessous l'a dit tout de suite, au lieu de livrer une sixième image fausse.
        let fil = """
        [
          { "id": "a", "userId": "2", "name": "Inès", "lastName": "Lambert", "text": "a couru 12,4 km · Sortie longue",
            "createdAt": "\(ilYAAujourdHui(3))", "distanceKm": 12.4, "durationSeconds": 4190,
            "avgPace": "5:38", "elevationGainM": 86, "isPersonalRecord": false,
            "contentKey": "long_run", "kudos": 7, "kudoedByMe": true, "commentsCount": 2,
            "kudosNames": ["Nina Moreau", "Margaux Hubert", "Sarah Benali"],
            "lastComment": { "name": "Nina", "lastName": "Moreau", "text": "\(commentaire())" },
            "routePreview": [
              [48.88120, 2.36900], [48.88433, 2.37412], [48.88739, 2.37922],
              [48.89030, 2.38427], [48.89303, 2.38924], [48.89557, 2.39413],
              [48.89796, 2.39893], [48.90026, 2.40362], [48.90253, 2.40822],
              [48.90486, 2.41273], [48.90732, 2.41717], [48.90996, 2.42155],
              [48.91278, 2.42590], [48.91791, 2.42728], [48.92135, 2.43087],
              [48.92204, 2.43532], [48.92000, 2.43891], [48.91626, 2.44029],
              [48.91229, 2.43463], [48.90836, 2.42895], [48.90454, 2.42325],
              [48.90084, 2.41750], [48.89728, 2.41170], [48.89385, 2.40584],
              [48.89050, 2.39992], [48.88721, 2.39393], [48.88390, 2.38789],
              [48.88054, 2.38178], [48.87707, 2.37563]
            ] },
          { "id": "b", "userId": "3", "name": "Margaux", "lastName": "Hubert", "text": "a couru 6,0 km · Fractionné",
            "createdAt": "\(ilYAAujourdHui(9))", "distanceKm": 6.0, "durationSeconds": 1764,
            "avgPace": "4:54", "isPersonalRecord": true,
            "contentKey": "vo2max_intervals", "kudos": 11, "kudoedByMe": false, "commentsCount": 4,
            "kudosNames": ["Inès Lambert", "Lina Diallo", "Nina Moreau"] },
          { "id": "c", "userId": "5", "name": "Lina", "lastName": "Diallo", "text": "a couru 8,2 km · Tempo",
            "createdAt": "\(ilYAAujourdHui(22))", "distanceKm": 8.2, "durationSeconds": 2583,
            "avgPace": "5:15", "elevationGainM": 42, "isPersonalRecord": false,
            "contentKey": "tempo_run", "kudos": 5, "kudoedByMe": false, "commentsCount": 1,
            "kudosNames": ["Nina Moreau"] }
        ]
        """

        // UN ÉCHEC BRUYANT, ET C'EST VOULU.
        //
        // C'était `try?`. Le tableau ci-dessus ne portait ni `joinedAt`, ni `activitiesCount`,
        // ni `badgeKeys` — trois champs NON optionnels de `LeaderboardRow` — donc le décodage
        // échouait, le cache restait nil, et l'écran du Club montrait son formulaire « Créer un
        // club » sous une accroche qui parle du fil du club. Rien ne l'a dit : le `?` avait
        // avalé l'erreur, et il a fallu une exécution complète et une relecture de l'image pour
        // s'en apercevoir.
        //
        // Ce code n'existe qu'en débogage et ne tourne que dans le simulateur des captures.
        // Mieux vaut qu'il s'arrête net, avec la raison, que de livrer une image fausse.
        // CE QUE LE PROFIL MONTRE, ET QU'IL ALLAIT CHERCHER AU SERVEUR.
        //
        // La grille Communauté dit la chose la plus utile qu'elle sache de chaque destination :
        // les abonnements, le club, la course la plus proche. En démonstration elle n'avait rien
        // à dire — pire, elle le demandait au serveur avec un jeton qui n'en est pas un, prenait
        // un 401, et remplaçait toute la section par « Session expirée ».
        //
        // Une demande en attente, et c'est exprès : c'est le seul élément de la grille qu'on ne
        // doit pas pouvoir manquer, donc le seul qu'une capture doit montrer.
        let amis = """
        {
          "isPrivate": false,
          "following": [
            { "id": "2", "name": "Inès", "lastName": "Lambert", "username": "ines", "isPrivate": false },
            { "id": "3", "name": "Margaux", "lastName": "Hubert", "username": "margaux", "isPrivate": false },
            { "id": "5", "name": "Lina", "lastName": "Diallo", "isPrivate": false }
          ],
          "followers": [
            { "id": "2", "name": "Inès", "lastName": "Lambert", "username": "ines", "isPrivate": false },
            { "id": "4", "name": "Sarah", "lastName": "Benali", "isPrivate": false }
          ],
          "incomingRequests": [
            { "id": "6", "name": "Camille", "lastName": "Roux", "isPrivate": false }
          ]
        }
        """

        // LA PAGE DE QUELQU'UN. Inès est déjà au classement, au fil et dans les abonnements :
        // la même personne d'un écran à l'autre, ce qui est exactement ce qu'une capture doit
        // montrer. Compte PUBLIC et `canSeeRuns` à vrai — l'état privé a son propre écran, qui
        // se photographie en basculant ces deux valeurs.
        let profil = """
        {
          "profile": {
            "id": "2", "name": "Inès", "lastName": "Lambert", "username": "ines",
            "bio": "Marathon de Paris, et un chien qui court plus vite que moi.",
            "isPrivate": false, "isMe": false, "followStatus": "accepted", "followsMe": true,
            "followers": 48, "following": 61, "runs": 142, "totalKm": 1284.6,
            "badgeKeys": ["firstRun", "tenRuns", "earlyRun", "streak7", "distance50"],
            "joinedAt": "\(ilYAJours(301))", "canSeeRuns": true
          },
          "items": []
        }
        """

        // Une vraie course, à une vraie date : la tuile affiche un compte à rebours, et c'est
        // précisément la ligne dont il faut vérifier qu'elle tient sur deux lignes.
        let course = """
        {
          "id": "demo-course", "name": "Marathon de Paris", "city": "Paris",
          "raceDate": "\(formateur.string(from: maintenant.addingTimeInterval(86_400 * 162)).prefix(10))",
          "distanceKm": 42.195, "discipline": "run", "followerCount": 143
        }
        """

        do {
            etat.cachedClubBoard = try decodeur.decode(ClubBoard.self, from: Data(tableau.utf8))
            etat.cachedClubFeed = try decodeur.decode([FeedItem].self, from: Data(fil.utf8))
            etat.cachedFriendsList = try decodeur.decode(FriendsList.self, from: Data(amis.utf8))
            etat.cachedNextRace = try decodeur.decode(RaceEvent.self, from: Data(course.utf8))
            // EXPLORER : deux itinéraires, quatre courses de quatre disciplines, trois clubs. Les courses
            // tombent à des dates qui font des mois différents, et une est de trail, une de HYROX : ce sont
            // les cinq filtres de l'écran qu'il faut pouvoir photographier.
            let jourDeCourse: (Int) -> String = { jours in
                String(formateur.string(from: maintenant.addingTimeInterval(86_400 * Double(jours))).prefix(10))
            }
            let itineraires = """
            [
              {
                "id": "r1", "name": "Boucle de la Coulée verte", "distanceKm": 8.1, "elevationGainM": 0,
                "preview": [[48.8213,2.2961],[48.8230,2.3002],[48.8262,2.3018],[48.8291,2.2990],[48.8296,2.2941],[48.8274,2.2905],[48.8243,2.2898],[48.8219,2.2921]],
                "startLat": 48.8213, "startLng": 2.2961, "locality": "Malakoff",
                "savesCount": 34, "saved": false, "createdAt": "\(ilYAJours(40))",
                "authorName": "Inès", "authorUsername": "ines"
              },
              {
                "id": "r2", "name": "Le tour du parc Frédéric Pic", "distanceKm": 5.2, "elevationGainM": 38,
                "preview": [[48.8120,2.3050],[48.8141,2.3092],[48.8168,2.3081],[48.8175,2.3033],[48.8150,2.3011]],
                "startLat": 48.8120, "startLng": 2.3050, "locality": "Vanves",
                "savesCount": 12, "saved": false, "createdAt": "\(ilYAJours(70))"
              }
            ]
            """
            let courses = """
            [
              { "id": "e1", "name": "Semi de Paris", "city": "Paris", "raceDate": "\(jourDeCourse(112))",
                "distanceKm": 21.0975, "discipline": "run", "followerCount": 3 },
              { "id": "demo-course", "name": "Marathon de Paris", "city": "Paris", "raceDate": "\(jourDeCourse(162))",
                "distanceKm": 42.195, "discipline": "run", "followerCount": 143 },
              { "id": "e3", "name": "Trail des Crêtes", "city": "Annecy", "raceDate": "\(jourDeCourse(215))",
                "distanceKm": 28.0, "elevationGainM": 1450, "discipline": "trail", "followerCount": 27 },
              { "id": "e4", "name": "HYROX Paris", "city": "Paris", "raceDate": "\(jourDeCourse(96))",
                "discipline": "hyrox", "followerCount": 58 }
            ]
            """
            let clubsSuggeres = """
            [
              { "id": "k1", "name": "Les Foulées du Canal", "city": "Malakoff", "memberCount": 18, "seancePrevue": true,
                "joinMode": "open" },
              { "id": "k2", "name": "Vanves Running", "city": "Vanves", "memberCount": 64, "actifRecemment": true,
                "joinMode": "request" },
              { "id": "k3", "name": "Paris Sud Trail", "city": "Paris", "memberCount": 41, "joinMode": "open" }
            ]
            """
            etat.cachedExplorerRoutes = sansItineraire ? [] : try decodeur.decode([SharedRoute].self, from: Data(itineraires.utf8))
            etat.cachedUpcomingRaces = try decodeur.decode([RaceEvent].self, from: Data(courses.utf8))
            etat.cachedSuggestedClubs = try decodeur.decode([ClubSearchResult].self, from: Data(clubsSuggeres.utf8))
            // Le mur, construit à partir du fil déjà semé : les mêmes sorties, chacune avec sa
            // provenance, plus une annonce de course. Les reconstruire à part en ferait deux jeux
            // de démonstration qui finiraient par ne plus raconter la même chose.
            let murBrut = """
            {
              "items": [],
              "racePosts": [
                {
                  "id": "p1", "raceId": "demo-course", "raceName": "Marathon de Paris",
                  "raceDate": "2027-04-04", "discipline": "run", "kind": "partner",
                  "text": "\(libre("Je vise 3h30, sorties longues le dimanche matin au bois. Quelqu'un sur ce rythme ?", en: "Aiming for 3:30, long runs on Sunday mornings in the woods. Anyone on that pace?", es: "Voy a por 3h30, tiradas largas los domingos por la mañana en el bosque. ¿Alguien a ese ritmo?"))",
                  "closed": false, "kudos": 4, "kudoedByMe": true, "createdAt": "\(ilYA(5))",
                  "author": { "id": "3", "name": "Margaux", "lastName": "Hubert", "isPrivate": false }
                }
              ]
            }
            """
            var mur = try decodeur.decode(WallPage.self, from: Data(murBrut.utf8))
            mur.items = (etat.cachedClubFeed ?? []).map { sortie in
                var copie = sortie
                copie.source = sortie.userId == "1" ? "moi" : "club"
                return copie
            }
            etat.cachedWall = mur

            // LA PAGE D'UNE COURSE. Trois coureurs dont deux partagent leur entraînement et un
            // non — c'est la distinction qui demande le plus de soin à l'affichage — et trois
            // messages dont une cession de dossard, pour que l'avertissement se photographie.
            let pageDeCourse = """
            {
              "race": {
                "id": "demo-course", "name": "Marathon de Paris", "city": "Paris",
                "raceDate": "2027-04-04", "distanceKm": 42.195, "discipline": "run",
                "followerCount": 143,
                "distancesKm": [42.195], "surface": "route",
                "registrationStatus": "fermee", "verifiedOn": "2026-11-22", "officialDate": true
              },
              "me": {
                "targetChrono": "3:45", "targetPaceSecPerKm": 320,
                "sharesTraining": true, "lookingForPartner": false
              },
              "runners": [
                { "id": "3", "name": "Margaux", "lastName": "Hubert", "isPrivate": false,
                  "followStatus": "accepted", "targetChrono": "3:30", "targetPaceSecPerKm": 298,
                  "lookingForPartner": true, "km4Weeks": 182.4, "runs4Weeks": 16,
                  "week": { "prevues": 5, "faites": 5 } },
                { "id": "2", "name": "Inès", "lastName": "Lambert", "username": "ines",
                  "isPrivate": false, "followStatus": "accepted", "targetChrono": "3:48",
                  "targetPaceSecPerKm": 324, "lookingForPartner": true,
                  "km4Weeks": 146.0, "runs4Weeks": 14,
                  "week": { "prevues": 4, "faites": 3 } },
                { "id": "1", "name": "Nina", "lastName": "Moreau", "isPrivate": false,
                  "targetChrono": "3:45", "targetPaceSecPerKm": 320, "lookingForPartner": false,
                  "km4Weeks": 158.2, "runs4Weeks": 15,
                  "week": { "prevues": 4, "faites": 4 } },
                { "id": "5", "name": "Lina", "lastName": "Diallo", "isPrivate": false, "targetChrono": "sub-4",
                  "lookingForPartner": false }
              ],
              "cohort": { "total": 143, "semaineConnue": 61, "toutFait": 24 },
              "posts": [
                { "id": "m1", "kind": "partner",
                  "text": "Je vise 3h30, sorties longues le dimanche matin au bois. Quelqu'un sur ce rythme ?",
                  "closed": false, "isMine": false, "kudos": 4, "kudoedByMe": true,
                  "createdAt": "\(ilYA(5))",
                  "author": { "id": "3", "name": "Margaux", "lastName": "Hubert", "isPrivate": false } },
                { "id": "m2", "kind": "bib_offer",
                  "text": "\(libre("Je cède mon dossard, blessure au genou. Distance marathon.", en: "Transferring my bib, knee injury. Marathon distance.", es: "Cedo mi dorsal, lesión de rodilla. Distancia maratón."))",
                  "closed": false, "isMine": false, "kudos": 1, "kudoedByMe": false,
                  "createdAt": "\(ilYA(26))",
                  "author": { "id": "5", "name": "Lina", "lastName": "Diallo", "isPrivate": false } },
                { "id": "m3", "kind": "message",
                  "text": "\(libre("Le ravito du 30e est à droite, pas à gauche comme l'an dernier.", en: "The aid station at 30K is on the right, not the left like last year.", es: "El avituallamiento del km 30 está a la derecha, no a la izquierda como el año pasado."))",
                  "closed": false, "isMine": false, "kudos": 11, "kudoedByMe": false,
                  "createdAt": "\(ilYA(52))",
                  "author": { "id": "2", "name": "Inès", "lastName": "Lambert", "isPrivate": false } }
              ]
            }
            """
            etat.cachedRacePage = try decodeur.decode(RacePage.self, from: Data(pageDeCourse.utf8))

            // LA SORTIE DÉROULÉE : la même que la première du fil — 12,4 km d'Inès — mais vue de
            // l'intérieur. C'est l'écran qui porte le plus de CHIFFRES de toute l'app : six
            // mesures, douze barres de splits et un profil de terrain. Autant d'occasions qu'un
            // détail soit faux sans que rien ne plante.
            //
            // Les altitudes sont d'accord avec le D+ annoncé : +67 m sur la montée, puis +19 m
            // sur la bosse du retour, soit les 86 m de la ligne « D+ ». Une capture où le profil
            // monte de trente mètres à côté d'un « 86 m » serait un bug invisible aux tests et
            // évident à l'œil — c'est exactement ce que ces images servent à attraper.
            //
            // Et les douze splits finissent par le plus rapide : la dernière barre est rose, et
            // c'est elle qui montre que l'échelle est relative aux splits de CETTE sortie.
            let sortie = """
            {
              "id": "a", "userId": "2", "name": "Inès", "lastName": "Lambert", "username": "ines",
              "text": "a couru 12,4 km · Sortie longue", "contentKey": "long_run",
              "createdAt": "\(ilYA(3))",
              "distanceKm": 12.4, "durationSeconds": 4190, "avgPace": "5:38",
              "elevationGainM": 86, "isPersonalRecord": false,
              "avgHeartRate": 154, "kcal": 812,
              "title": "Boucle du canal", "note": "Parfait au lever du jour, personne sur la berge.",
              "kudos": 7, "kudoedByMe": true, "commentsCount": 2, "isMine": false,
              "splits": ["5:52","5:44","5:39","5:35","5:31","5:28","5:33","5:41","5:47","5:36","5:29","5:20"],
              "routePreview": [
                [48.88120, 2.36900], [48.88433, 2.37412], [48.88739, 2.37922],
                [48.89030, 2.38427], [48.89303, 2.38924], [48.89557, 2.39413],
                [48.89796, 2.39893], [48.90026, 2.40362], [48.90253, 2.40822],
                [48.90486, 2.41273], [48.90732, 2.41717], [48.90996, 2.42155],
                [48.91278, 2.42590], [48.91791, 2.42728], [48.92135, 2.43087],
                [48.92204, 2.43532], [48.92000, 2.43891], [48.91626, 2.44029],
                [48.91229, 2.43463], [48.90836, 2.42895], [48.90454, 2.42325],
                [48.90084, 2.41750], [48.89728, 2.41170], [48.89385, 2.40584],
                [48.89050, 2.39992], [48.88721, 2.39393], [48.88390, 2.38789],
                [48.88054, 2.38178], [48.87707, 2.37563]
              ],
              "routeAltitudes": [
                30, 35, 41, 47, 53, 58, 63, 68, 73, 77,
                81, 85, 89, 93, 97, 92, 86, 80, 85, 91,
                96, 99, 92, 82, 72, 62, 52, 43, 35
              ]
            }
            """
            etat.cachedActivityDetail = try decodeur.decode(ActivityDetail.self, from: Data(sortie.utf8))

            // CE QUE LE CLUB PRÉPARE, ET CE QU'IL A FAIT DE MIEUX. Les deux sections qui
            // distinguent un club d'un classement — et les deux qui, vides, feraient passer
            // l'aperçu pour un écran inachevé sur une capture de l'App Store.
            //
            // Les records pointent vers de VRAIES sorties du fil de démonstration : chacun
            // s'ouvre, et atterrit sur la sortie déroulée. Un record qui mène à une page vide
            // serait pire que pas de record du tout.
            // LES MÊMES DEUX TITRES QUE LES SÉANCES À VENIR : l'historique du club rejoue les
            // rendez-vous hebdomadaires, donc il les nomme pareil.
            let sortieLongue = titreSortieLongue
            let fractionnePiste = titreFractionnePiste
            let pepites = """
            {
              "races": [
                {
                  "race": { "id": "demo-course", "name": "Marathon de Paris", "city": "Paris",
                            "raceDate": "2027-04-04", "distanceKm": 42.195, "discipline": "run" },
                  "members": 3,
                  "runners": [
                    { "id": "1", "name": "Nina", "lastName": "Moreau" },
                    { "id": "2", "name": "Inès", "lastName": "Lambert" },
                    { "id": "3", "name": "Margaux", "lastName": "Hubert" }
                  ]
                },
                {
                  "race": { "id": "demo-20km", "name": "20 km de Paris", "city": "Paris",
                            "raceDate": "2026-10-11", "distanceKm": 20.0, "discipline": "run" },
                  "members": 2,
                  "runners": [
                    { "id": "4", "name": "Sarah", "lastName": "Benali" },
                    { "id": "5", "name": "Lina", "lastName": "Diallo" }
                  ]
                }
              ],
              "records": [
                { "genre": "distance", "activityId": "a", "userId": "2", "name": "Inès", "lastName": "Lambert",
                  "createdAt": "\(ilYA(3))", "distanceKm": 12.4, "durationSeconds": 4190,
                  "elevationGainM": 86, "secPerKm": 337.9 },
                { "genre": "allure", "activityId": "b", "userId": "3", "name": "Margaux", "lastName": "Hubert",
                  "createdAt": "\(ilYA(9))", "distanceKm": 6.0, "durationSeconds": 1764,
                  "secPerKm": 294.0 },
                { "genre": "denivele", "activityId": "c", "userId": "5", "name": "Lina", "lastName": "Diallo",
                  "createdAt": "\(ilYA(22))", "distanceKm": 8.2, "durationSeconds": 2583,
                  "elevationGainM": 42, "secPerKm": 315.0 }
              ],
              "bestWeek": { "startsAt": "\(ilYAJours(24))", "km": 212.4, "runners": 7 },
              "sessionHistory": {
                "total": 41, "averageAttendees": 17,
                "recent": [
                  { "title": "\(sortieLongue)", "heldAt": "\(ilYAJours(6))", "attendees": 28 },
                  { "title": "\(fractionnePiste)", "heldAt": "\(ilYAJours(9))", "attendees": 14 },
                  { "title": "\(sortieLongue)", "heldAt": "\(ilYAJours(13))", "attendees": 22 }
                ]
              }
            }
            """
            etat.cachedClubHighlights = try decodeur.decode(ClubHighlights.self, from: Data(pepites.utf8))

            // LE MUR DU CLUB. Trois messages dont une réponse : c'est ce qu'il faut pour que la
            // capture montre une CONVERSATION et pas trois annonces. Un mur où personne ne se
            // répond ressemble à un panneau d'affichage.
            let murDuClub = """
            {
              "posts": [
                { "id": "mc1", "parentId": null,
                  "text": "\(libre("La berge est fermée jusqu'au 12 entre les deux ponts. On passe par la rue de Crimée en attendant.", en: "The towpath is closed until the 12th between the two bridges. We go via rue de Crimée in the meantime.", es: "El paseo del canal está cerrado hasta el día 12 entre los dos puentes. Mientras tanto pasamos por la rue de Crimée."))",
                  "createdAt": "\(ilYA(6))", "kudos": 5, "kudoedByMe": false, "isMine": false,
                  "author": { "id": "3", "name": "Margaux", "lastName": "Hubert", "isPrivate": false } },
                { "id": "mc2", "parentId": "mc1",
                  "text": "\(libre("Merci, j'allais y aller ce soir !", en: "Thanks, I was heading there tonight!", es: "¡Gracias, iba a ir esta noche!"))",
                  "createdAt": "\(ilYA(5))", "kudos": 1, "kudoedByMe": true, "isMine": false,
                  "author": { "id": "4", "name": "Sarah", "lastName": "Benali", "isPrivate": false } },
                { "id": "mc3", "parentId": null,
                  "text": "\(libre("Bienvenue à Lina qui nous rejoint cette semaine", en: "Welcome to Lina, who joins us this week", es: "Bienvenida a Lina, que se une esta semana"))",
                  "createdAt": "\(ilYA(30))", "kudos": 9, "kudoedByMe": true, "isMine": false,
                  "author": { "id": "2", "name": "Inès", "lastName": "Lambert", "isPrivate": false } }
              ]
            }
            """
            etat.cachedClubPosts = try decodeur.decode(ClubPostsResponse.self, from: Data(murDuClub.utf8)).posts

            var sienne = try decodeur.decode(PublicProfilePage.self, from: Data(profil.utf8))
            // Ses sorties sont celles du fil de démonstration qui lui appartiennent : une page de
            // profil avec des cartes vides ne dirait rien de ce qu'elle doit montrer.
            sienne.items = (etat.cachedClubFeed ?? []).filter { $0.userId == "2" }
            etat.cachedPublicProfile = sienne
        } catch {
            preconditionFailure("Le club de démonstration ne se décode pas : \(error)")
        }

        // Le cache ne suffit pas : `ClubView` affiche son écran de connexion AVANT de le
        // regarder. Une session de démonstration ouvre la porte ; elle ne vaut que pour ce
        // processus, n'est pas rangée dans le trousseau, et ne sert jamais à parler au serveur —
        // `loadIfSignedIn` ne l'appelle pas en démonstration.
        //
        // Le XP est celui du profil et celui du classement : trois nombres identiques, trois
        // endroits, et c'est la seule capture où l'incohérence se verrait d'un coup d'œil.
        etat.auth.poserUneSessionDeDemonstration(
            AuthenticatedUser(id: "1", name: "Nina", xpTotal: 4_180, lastName: "Moreau",
                              username: "nina")
        )
    }

    /// Une conversation courte, et qui montre ce que le coach sait faire : il a LU les séances.
    ///
    /// Une capture d'écran de messagerie se juge en une seconde. « Bonjour, comment puis-je
    /// t'aider ? » prouverait seulement qu'un champ de texte existe ; une réponse qui cite le
    /// fractionné de mardi prouve ce que la fiche promet — « Il a lu tes dernières séances ».
    ///
    /// # POURQUOI CES TROIS TRADUCTIONS SONT ÉCRITES ICI, ET PAS DANS LE CATALOGUE
    ///
    /// C'est le seul des six écrans dont le contenu ne se retraduit pas tout seul. Le fil du club
    /// passe par `contentKey`, qui refabrique sa phrase dans la langue du lecteur ; l'historique
    /// et les statistiques passent par `SessionKind.titleKey` ; le plan aussi. Une conversation,
    /// elle, est du texte libre.
    ///
    /// Les mettre au catalogue y ferait entrer trois phrases de démonstration qui partiraient
    /// dans la construction envoyée à l'App Store — un catalogue est livré en entier, et celles-ci
    /// n'ont rien à y faire. Un `switch` sur la langue, dans un fichier qui n'existe qu'en
    /// débogage, garde la fausse conversation hors du binaire réel.
    /// L'instant où la fausse conversation du coach est plantée : cinq heures en arrière, mais
    /// JAMAIS avant le début du jour courant.
    ///
    /// # CE QUE LA BORNE EMPÊCHE
    ///
    /// Sans elle, une chaîne qui tourne à 03 h 00 pose le message à 22 h 00 la veille, et la
    /// capture `3-coach` — une des six livrées à Apple — affiche un séparateur « HIER » au-dessus
    /// de la conversation. C'est arrivé : trois exécutions comparées, deux après minuit qui
    /// s'accordaient et une troisième à 07 h 00 qui ne s'accordait plus. Voir l'en-tête de
    /// `ci_scripts/comparer.py` — « deux exécutions qui s'accordent ne font pas une
    /// reproductibilité ».
    ///
    /// # POURQUOI CETTE FONCTION EXISTE À PART
    ///
    /// Elle était écrite en deux lignes dans `conversation`, et ne pouvait donc être vérifiée
    /// QUE par une exécution de la chaîne avant 05 h 00 — c'est-à-dire par le hasard de l'heure
    /// à laquelle quelqu'un pousse. Sortie, elle se vérifie à toute heure, et
    /// `CaptureSeedHeureTests` le fait pour les vingt-quatre.
    /// Une activité d'amie tombe AUJOURD'HUI, à toute heure de campagne.
    ///
    /// `ProfileView` compte les activités du jour — « 2 sorties aujourd'hui ». Avec un simple
    /// recul en heures, « il y a 22 h » est HIER à 6 h du matin et AUJOURD'HUI à 23 h : la carte
    /// disait 2 ou 3 selon l'heure à laquelle la machine tournait. C'est ce qui a fait différer
    /// `profil-bas.png` entre les runs 160 et 162, en même temps que les badges.
    ///
    /// Même borne que `poseDeLaConversation`, et pour la même raison : le recul est gardé tant
    /// qu'il tient dans la journée, raboté au début du jour sinon. Un recul ne peut pas être à la
    /// fois stable en affichage relatif et stable en jour — il faut choisir, et c'est le jour qui
    /// porte un nombre à l'écran.
    static func poseDUneActiviteDuJour(_ maintenant: Date, ilYA heures: Int) -> Date {
        let ceMatin = Calendar.current.startOfDay(for: maintenant)
        return max(maintenant.addingTimeInterval(-Double(heures) * 3600), ceMatin)
    }

    static func poseDeLaConversation(_ maintenant: Date) -> Date {
        let ceMatin = Calendar.current.startOfDay(for: maintenant)
        return max(maintenant.addingTimeInterval(-3600 * 5), ceMatin)
    }

    private static func conversation(maintenant: Date) -> [ChatMessage] {
        let (question, reponse) = echange()
        // CINQ HEURES EN ARRIÈRE, MAIS JAMAIS AVANT CE MATIN.
        //
        // L'écran du Coach porte un séparateur de jour au-dessus de la conversation, et il
        // disait « HIER » ou « AUJOURD'HUI » selon l'HEURE à laquelle la chaîne tournait :
        // cinq heures avant 07 h 00 tombent ce matin, cinq heures avant 01 h 18 tombent hier
        // soir. `3-coach` est l'une des six images envoyées à Apple, et elle changeait donc de
        // texte d'une exécution à l'autre sans que personne ne l'ait décidé. Relevé le
        // 8 novembre 2026 en comparant deux exécutions séparées de six heures.
        //
        // `startOfDay` est toujours dans le passé — sauf à minuit pile, où il vaut l'instant
        // même — donc le message reste antérieur à maintenant quoi qu'il arrive, et il reste
        // du jour courant. Une conversation de coaching datée d'aujourd'hui est aussi ce
        // qu'on veut MONTRER : un coach qui a répondu ce matin.
        let pose = Self.poseDeLaConversation(maintenant)
        return [
            ChatMessage(role: .user, text: question, timestamp: pose),
            ChatMessage(role: .coach, text: reponse,
                        timestamp: pose.addingTimeInterval(40)),
        ]
    }

    private static func echange() -> (String, String) {
        switch Locale.current.language.languageCode?.identifier {
        case "en":
            return (
                "Tuesday's intervals felt brutal, I finished in bits. Should I worry about the 10K?",
                "You held all six reps at 4:38, faster than your target pace: finishing a session like that hard is a sign it was pitched right, not that it was too hard. Your last three long runs have gained twenty seconds per kilometre. Keep Thursday in Z2, and we'll find the speed again on Saturday."
            )
        case "es":
            return (
                "Las series del martes se me hicieron durísimas, acabé hecha polvo. ¿Me preocupo por el 10K?",
                "Aguantaste las seis repeticiones a 4:38, más rápido que tu ritmo objetivo: acabar así de dura una sesión como esa es señal de que estaba bien calibrada, no de que fuera excesiva. Tus tres últimas tiradas largas han ganado veinte segundos por kilómetro. Deja el jueves en Z2, y el sábado recuperamos velocidad."
            )
        default:
            return (
                "Le fractionné de mardi m'a paru très dur, j'ai fini à l'agonie. Je m'inquiète pour le 10 km ?",
                "Tu as tenu les six répétitions à 4:38, soit plus vite que l'allure cible : finir dur sur une séance comme celle-là est le signe qu'elle était bien calibrée, pas qu'elle était trop dure. Tes trois dernières sorties longues ont gagné vingt secondes au kilomètre. Garde la séance de jeudi en Z2, et on retrouve de la vitesse samedi."
            )
        }
    }

    /// Le commentaire du fil, dans la langue de la capture.
    ///
    /// Même raison que `echange()` juste au-dessus : c'est du texte libre, que rien dans l'app
    /// ne sait retraduire. Le reste du fil passe par `contentKey` et se refabrique tout seul —
    /// « a couru 6,0 km · Fractionné VMA » devient « ran 6.0 km · VO2max intervals » sans que
    /// la graine n'ait à le savoir. Une phrase écrite par quelqu'un, non.
    ///
    /// Et ça s'est vu : la série anglaise affichait « Belle allure sur la fin ! » sous une
    /// carte par ailleurs entièrement traduite.
    private static func commentaire() -> String {
        libre("Belle allure sur la fin !",
              en: "Great pace on the last stretch!",
              es: "¡Qué ritmo en el tramo final!")
    }

    /// LES DEUX RENDEZ-VOUS HEBDOMADAIRES DU CLUB, NOMMÉS UNE SEULE FOIS.
    ///
    /// Ils paraissent à deux endroits — les séances à venir et l'historique des séances — et
    /// c'est le même rendez-vous : deux copies finiraient par diverger, et le club annoncerait
    /// une sortie qu'il n'a jamais tenue.
    private static var titreSortieLongue: String {
        libre("Sortie longue au canal", en: "Long run along the canal", es: "Tirada larga por el canal")
    }

    private static var titreFractionnePiste: String {
        libre("Fractionné sur piste", en: "Track intervals", es: "Series en pista")
    }

    /// LE TEXTE LIBRE DE LA DÉMONSTRATION, DANS LA LANGUE DE LA CAPTURE.
    ///
    /// Trois phrases passaient déjà par un `switch` écrit à la main — la question au coach, sa
    /// réponse, un commentaire du fil — avec la bonne raison : rien dans l'app ne sait
    /// retraduire une phrase écrite par quelqu'un. Le reste du fil se refabrique tout seul à
    /// partir de `contentKey`, et c'est pour ça qu'il paraissait traduit.
    ///
    /// ONZE AUTRES NE PASSAIENT PAR RIEN, et ça se voit sur la capture espagnole de la fiche
    /// App Store : sous un écran par ailleurs entièrement en espagnol, la description du club
    /// s'affiche en français. La règle est la même pour toutes ; ce passeur évite d'écrire le
    /// même `switch` onze fois.
    ///
    /// Les noms propres n'y passent pas : « Les Foulées du Canal », « Bassin de la Villette »,
    /// « Stade Jules-Ladoumègue » et les prénoms restent ce qu'ils sont dans les trois langues —
    /// un club parisien reste un club parisien.
    private static func libre(_ fr: String, en: String, es: String) -> String {
        switch Locale.current.language.languageCode?.identifier {
        case "en": return en
        case "es": return es
        default: return fr
        }
    }

    /// Une préparation de 10 km en cours : une date devant soi, un chrono visé, quatre jours par
    /// semaine. C'est l'objectif le plus choisi, et celui dont toutes les accroches parlent.
    private static func resultat(maintenant: Date, hyrox: Bool = false) -> AdaptivePlanEngine.OnboardingResult {
        let calendrier = Calendar.current
        return AdaptivePlanEngine.OnboardingResult(
            name: "Nina",
            lastName: "Moreau",
            birthdate: calendrier.date(byAdding: .year, value: -31, to: maintenant),
            sex: "female",
            goal: hyrox ? .hyrox : .race,
            raceDistance: hyrox ? nil : .k10,
            raceDistanceCustom: nil,
            raceElevationGainM: nil,
            raceChrono: hyrox ? "1:30:00" : "47:30",
            // Six semaines devant : assez pour que le plan soit en plein bloc spécifique, donc
            // que l'écran du plan montre autre chose que des footings de base.
            raceDate: calendrier.date(byAdding: .weekOfYear, value: hyrox ? 14 : 6, to: maintenant),
            hyroxDivision: hyrox ? HyroxDivision.hommes.rawValue : nil,
            triathlonFormat: nil,
            nageNiveau: nil,
            duathlonFormat: nil,
            tempsSemaineMin: 60, tempsWeekEndMin: 120,
            volumeActuel: VolumeActuel.troisOuQuatre.rawValue,
            plusLongueSortie: PlusLongueSortie.de10a15.rawValue,
            allureFooting: nil,
            runningDays: [0, 2, 4, 6],
            preferredLongRunDay: 6,
            level: .intermediaire,
            connectedSources: [.apple],
            weightNowKg: nil,
            weightTargetKg: nil,
            heightCm: nil,
            focusArea: nil,
            bestRecentPerf: "10 km en 49:12",
            lastRanRecency: nil,
            injuryArea: nil,
            injuryWhen: nil, terrains: [], autresSports: [],
            weeklyTimeBudget: nil,
            preferredTimeOfDay: nil,
            // LE SUIVI DE CYCLE EST ALLUMÉ, et c'est pour qu'il EXISTE en image.
            //
            // Il était éteint, donc `cyclePhase` rendait nil, donc la ligne de phase ne se
            // dessinait jamais. Vérifié le 13 novembre en cherchant la teinte du cycle dans
            // toute la campagne : zéro pixel, sur cent quarante-sept images. La fonctionnalité
            // est dans l'app, elle a ses jetons, ses contrastes mesurés — et personne ne l'a
            // jamais vue. Une page qu'on ne photographie pas est une page qu'on juge de mémoire.
            //
            // LA DATE EST RELATIVE, pour que la phase ne dépende pas du jour où la campagne
            // tourne. Huit jours avant minuit donne le neuvième jour du cycle. Avec les 28 jours
            // ci-dessous l'ovulation tombe au quatorzième, donc la phase folliculaire court du
            // sixième au douzième : le neuvième est à trois jours de chaque borne, et aucune
            // dérive d'heure ne peut le faire basculer.
            //
            // C'est une ENTRÉE, contrairement à la séance du jour que j'avais voulu poser
            // directement le matin même — celle-là était un dérivé, et la génération l'écrasait.
            cycleTrackingEnabled: true,
            lastPeriodStartDate: Calendar.current.date(
                byAdding: .day, value: -8, to: Calendar.current.startOfDay(for: .now)),
            averageCycleLengthDays: 28
        )
    }

    /// Huit semaines d'historique, qui PROGRESSENT.
    ///
    /// L'écran des statistiques trace une courbe d'allure : un historique où toutes les sorties
    /// se valent y dessine une ligne plate, c'est-à-dire la capture la moins convaincante qu'une
    /// app d'entraînement puisse publier. Les allures descendent donc de 5:50 à 5:06 au fil des
    /// semaines, avec du bruit — une courbe parfaitement lisse ne ressemble à personne.
    /// UN TRACÉ PLAUSIBLE, FABRIQUÉ, ET POURQUOI IL EN FAUT UN.
    ///
    /// Les seize sorties de démonstration n'en avaient AUCUN. Conséquence invisible depuis le
    /// code et évidente sur une image : partout où l'app dessine une route — la vignette d'une
    /// ligne d'historique, le bandeau de l'accueil — le profil de démonstration tombait sur le
    /// repli, un petit coureur gris dans un carré. Seize fois de suite dans l'historique.
    ///
    /// Et ce profil est celui qui fabrique LES CAPTURES DE LA FICHE APP STORE. Les images
    /// publiées montraient donc des carrés gris là où l'app, chez quelqu'un qui court avec, trace
    /// des routes. C'est la seule partie de ce fichier qui ait un effet hors de l'atelier.
    ///
    /// Ce n'est pas une vraie trace GPS et ça n'essaie pas de l'être : c'est une boucle de rues
    /// dont les virages dépendent de la graine. Deux sorties de même longueur ne se ressemblent
    /// donc pas, et la longueur du tracé est celle de la sortie.
    ///
    /// Déterministe, exprès : une capture qui change de dessin à chaque exécution ne se compare
    /// pas à la précédente.
    private static func trace(graine: Int, km: Double) -> [RunRecord.RoutePoint] {
        // Le bassin de la Villette — le club de démonstration court à Paris 19e.
        let centreLat = 48.8886, centreLng = 2.3770
        let parDegreLat = 111.0
        let parDegreLng = 111.0 * cos(centreLat * .pi / 180)

        // DES RUES, PLUS DES FLEURS (19 décembre 2026).
        //
        // La boucle à trois harmoniques dessinait des fleurs et des haricots : sur le mur de la
        // collection et sur les affiches de la fiche App Store, seize formes molles qui ne
        // ressemblaient à aucune sortie. Un parcours en ville suit des rues : des lignes droites,
        // des virages à angle droit sur une trame un peu tournée, puis le retour vers le départ.
        // Les coins sont ensuite arrondis, comme un tracé GPS vu d'en haut.
        var etat = (graine * 7919 + 13) % 233_280
        func hasard() -> Double {
            etat = (etat * 9301 + 49297) % 233_280
            return Double(etat) / 233_280
        }
        let quart = Double.pi / 2
        let trame = 0.35 + hasard() * 0.3
        var cap = trame + Double(Int(hasard() * 4)) * quart
        var x = 0.0, y = 0.0
        var sommets: [(x: Double, y: Double)] = [(0, 0)]
        let aller = 9
        for i in 0..<(aller * 3) {
            let retour = i >= aller
            if retour {
                let versLeDepart = atan2(-y, -x)
                cap = trame + ((versLeDepart - trame) / quart).rounded() * quart
            } else if hasard() < 0.7 {
                cap += (hasard() < 0.5 ? 1 : -1) * (hasard() < 0.85 ? quart : quart / 2)
            }
            let longueur = 1 + hasard() * 2.5
            x += cos(cap) * longueur
            y += sin(cap) * longueur
            sommets.append((x, y))
            if retour && hypot(x, y) < 2 { break }
        }
        sommets.append((0, 0))

        // Deux passes de Chaikin : la première ne rogne que les coins, la seconde les arrondit.
        for coupe in [0.12, 0.25] {
            var lisse = [sommets[0]]
            for k in 0..<(sommets.count - 1) {
                let a = sommets[k], b = sommets[k + 1]
                lisse.append(((1 - coupe) * a.x + coupe * b.x, (1 - coupe) * a.y + coupe * b.y))
                lisse.append((coupe * a.x + (1 - coupe) * b.x, coupe * a.y + (1 - coupe) * b.y))
            }
            lisse.append(sommets[sommets.count - 1])
            sommets = lisse
        }

        // À l'échelle : la longueur du tracé est la distance de la sortie, et il est centré sur
        // le bassin.
        var longueurTotale = 0.0
        for k in 1..<sommets.count {
            longueurTotale += hypot(sommets[k].x - sommets[k - 1].x, sommets[k].y - sommets[k - 1].y)
        }
        let echelle = longueurTotale > 0 ? km / longueurTotale : 0
        let milieuX = sommets.map { $0.x }.reduce(0, +) / Double(sommets.count)
        let milieuY = sommets.map { $0.y }.reduce(0, +) / Double(sommets.count)
        return sommets.enumerated().map { rang, p in
            let t = Double(rang) / Double(sommets.count) * 2 * .pi
            return RunRecord.RoutePoint(lat: centreLat + (p.y - milieuY) * echelle / parDegreLat,
                                        lng: centreLng + (p.x - milieuX) * echelle / parDegreLng,
                                        altitude: 35 + 8 * sin(3 * t + Double(graine % 7) * 0.9))
        }
    }

    /// LA FRÉQUENCE CARDIAQUE MOYENNE D'UNE SÉANCE, PAR TYPE DE SÉANCE.
    ///
    /// Les seize sorties de démonstration portaient toutes `148`. Seize fois le même chiffre dans
    /// une colonne, sur les captures publiées à l'App Store : c'est le détail qui dit « ces
    /// données sont inventées », et il le dit sur la fiche que quelqu'un lit avant de télécharger.
    ///
    /// # LE FRACTIONNÉ N'EST PAS LE PLUS HAUT, ET C'EST LE POINT
    ///
    /// Ces valeurs sont des MOYENNES DE SÉANCE, échauffement, récupérations et retour au calme
    /// compris — pas des pics. Un fractionné VMA touche Z5 pendant ses répétitions, mais ses
    /// trottinements de récupération et son échauffement tirent la moyenne vers le bas : elle
    /// finit SOUS celle d'un tempo, qui est un effort continu au seuil. Mettre 175 en moyenne sur
    /// un fractionné serait écrire un chiffre faux sur une capture d'écran de l'App Store.
    ///
    /// Les cinq valeurs, pour une coureuse de niveau intermédiaire (FC max ≈ 190) :
    ///
    ///   · footing facile — Z2 franc, 136 ;
    ///   · footing d'endurance — Z2-3, 146 ;
    ///   · sortie longue — Z2, 144 : un peu au-dessus du footing facile à cause de la dérive
    ///     cardiaque, qui monte de quelques battements sur une heure et demie à allure constante ;
    ///   · tempo — bloc au seuil plus échauffement, 158, la plus haute des cinq ;
    ///   · fractionné VMA — 152, pour la raison écrite au-dessus.
    ///
    /// La graine décale de quelques battements d'une sortie à l'autre : deux footings du même mois
    /// n'ont pas la même moyenne au battement près, et une colonne de valeurs identiques se
    /// remarque autant qu'un seul chiffre répété.
    private static func fcMoyenne(kind: SessionKind, graine: Int) -> Int {
        let base: Int
        switch kind {
        case .easyFooting: base = 136
        case .enduranceFooting: base = 146
        case .longRun: base = 144
        case .tempoRun: base = 158
        case .vo2maxIntervals: base = 152
        default: base = 145
        }
        // −2, −1, 0, +1, +2 puis on reboucle : déterministe, donc la même capture deux fois de
        // suite donne la même image.
        //
        // C'ÉTAIT ±4, ET ÇA EFFAÇAIT CE QUE LES BASES DISENT. Six points séparent le tempo (158)
        // du fractionné VMA (152) : une séance de VMA tourne EN MOYENNE plus bas qu'un tempo,
        // parce que l'échauffement et les récupérations tirent la moyenne vers le bas, et c'est
        // précisément ce que cette donnée de démonstration doit montrer. Avec ±4, les deux
        // plages se chevauchaient (148–156 contre 154–162) : sur l'historique, le fractionné du
        // 27 octobre affichait « FC moy 156 » et le tempo du 3 novembre « FC moy 156 » aussi.
        // Vu sur la capture, pas dans le code.
        //
        // ET LE PAS EST D'UN POINT, PAS DE DEUX. Un pas de deux sur cinq valeurs rouvrait le
        // chevauchement ; un pas de deux sur trois valeurs le fermait mais effaçait la variété —
        // les seize sorties sont espacées de six rangs par type, donc toutes les séances d'un
        // même type tombaient sur le MÊME reste modulo 3, et l'endurance affichait trois fois
        // 144. C'est le défaut « FC 148 seize fois » en miniature, et je l'ai vu en relisant le
        // relevé plutôt qu'en relisant la formule.
        return base + (graine % 5) - 2
    }

    /// L'HEURE D'UNE SORTIE EST POSÉE, PAS HÉRITÉE DE LA CAMPAGNE.
    ///
    /// `ClubBadgeEngine` lit l'heure de chaque sortie : avant 7 h donne « Lève-tôt », à partir de
    /// 21 h donne « Course de nuit ». Or l'historique était planté à `maintenant - N jours`, donc
    /// à l'HEURE où la machine tourne. Une campagne à 18 h rendait « Badges · 6 sur 16 » ; la
    /// même, à 22 h, rendait « 7 sur 16 » avec « Course de nuit » allumé et tous les badges
    /// suivants décalés d'une case. Neuf images sur trois langues et deux thèmes.
    ///
    /// Ça s'est vu en comparant les runs 160 et 162 — un écart que j'ai d'abord cru venir d'une
    /// découpe de vue. Et `4-club.png`, une des six images livrées à Apple, en dépendait : selon
    /// l'heure, Apple recevait un profil avec ce badge ou sans.
    ///
    /// C'est la TROISIÈME fois que ce défaut revient sur un cas frère. Le fichier porte déjà la
    /// leçon pour les sorties de groupe — « un décalage en heures depuis l'instant de la capture
    /// donne “DEMAIN · 13:01” ou “VEN. · 06:01” selon le moment où la machine a pris la photo » —
    /// et `CaptureSeedHeureTests` la porte pour la conversation du coach. Les deux posent l'heure
    /// et calculent le jour. L'historique ne le faisait pas.
    ///
    /// Les heures choisies sont plausibles et toutes dans `7..<21`, donc aucun des deux badges
    /// horaires ne s'allume par accident : la sortie longue le matin, le fractionné le soir comme
    /// une séance de club, le reste au petit matin ou après le travail.
    ///
    /// Ce que ça ne règle pas : le JOUR de la semaine dérive toujours avec la date de campagne.
    /// Mesuré sur les sept jours possibles, le compte de sorties de week-end va de 0 à 6, et
    /// `weekendWarrior` en exige dix — le badge n'est donc jamais atteint, quelle que soit la
    /// date. C'est vérifié, pas supposé.
    static func heureDeLaSortie(_ kind: SessionKind) -> Int {
        switch kind {
        case .longRun, .specificLongRun: return 9
        case .vo2maxIntervals, .lightIntervals: return 19
        case .tempoRun: return 18
        default: return 8
        }
    }

    /// LES SÉANCES FAITES DE LA DÉMONSTRATION : un programme 10 km de huit semaines, terminé la
    /// semaine dernière. Une base avec une séance manquée (médaille cerclée), un spécifique et un
    /// affûtage tenus (médailles pleines), quatre semaines tenues d'affilée.
    static func bilansDeDemonstration(maintenant: Date) -> [BilanDeSemaine] {
        let calendrier = AdaptivePlanEngine.mondayCalendar
        let lundiCourant = PlanSemaineModele.lundi(de: maintenant)
        guard let debut = calendrier.date(byAdding: .weekOfYear, value: -8, to: lundiCourant) else { return [] }
        let semaines: [(AdaptivePlanEngine.TrainingBlock, Int, Int)] = [
            (.base, 3, 3), (.base, 3, 3), (.base, 4, 4), (.deload, 3, 2),
            (.specifique, 4, 4), (.specifique, 4, 4), (.specifique, 4, 4), (.affutage, 3, 3),
        ]
        return semaines.enumerated().compactMap { rang, semaine in
            guard let lundi = calendrier.date(byAdding: .weekOfYear, value: rang, to: debut) else { return nil }
            return BilanDeSemaine(lundi: lundi, numero: rang + 1, bloc: semaine.0.rawValue,
                                  prevues: semaine.1, faites: semaine.2,
                                  debutDuProgramme: debut, totalSemaines: semaines.count)
        }
    }

    static func historique(maintenant: Date) -> [RunRecord] {
        let calendrier = Calendar.current
        // (jours en arrière, km, secondes/km, type de séance)
        let sorties: [(Int, Double, Double, SessionKind)] = [
            (2, 8.1, 318, .enduranceFooting), (4, 6.0, 306, .tempoRun),
            (6, 14.2, 330, .longRun), (9, 7.5, 320, .easyFooting),
            (11, 9.0, 310, .vo2maxIntervals), (13, 13.0, 334, .longRun),
            (16, 7.2, 324, .enduranceFooting), (18, 8.6, 314, .tempoRun),
            (20, 12.4, 338, .longRun), (23, 6.8, 328, .easyFooting),
            (25, 8.0, 318, .vo2maxIntervals), (27, 11.8, 342, .longRun),
            (31, 6.5, 332, .enduranceFooting), (34, 10.5, 346, .longRun),
            (38, 6.0, 338, .easyFooting), (41, 9.6, 350, .longRun),
        ]
        return sorties.enumerated().map { rang, sortie in
            let (jours, km, secParKm, kind) = sortie
            let releve = AdaptivePlanEngine.buildRunRecord(
                // Le libellé de la séance, et non « Sortie » seize fois. Traduit à l'ÉCRITURE,
                // comme le fait `AddRunSheet` : ce champ porte aussi du texte libre venu de
                // Strava, donc il n'est pas relu au catalogue. `titreAffiche` préfère de toute
                // façon `sessionKind`, qui est posé juste en dessous — ce titre est le repli.
                title: String(localized: String.LocalizationValue(kind.titleKey)),
                elapsedSeconds: km * secParKm,
                distanceKm: km,
                kcal: Calories.estimate(.run, distanceKm: km, durationMinutes: Int(km * secParKm / 60)),
                avgHeartRate: fcMoyenne(kind: kind, graine: rang),
                elevationGainM: Int(km * 6),
                sessionKind: kind
            )
            let jour = calendrier.date(byAdding: .day, value: -jours, to: maintenant) ?? maintenant
            // La minute vient du rang, pas de l'horloge : déterministe, et seize sorties qui
            // tombent toutes à l'heure pile sentent la donnée fabriquée.
            releve.date = calendrier.date(bySettingHour: Self.heureDeLaSortie(kind),
                                          minute: (rang * 7) % 60, second: 0, of: jour) ?? jour
            // Déjà débriefées : une course en attente de ressenti ouvre une feuille modale au
            // lancement, qui viendrait se poser au milieu de la capture.
            releve.debriefedAt = releve.date
            // Le rang sert de graine : chaque sortie a son dessin, et le même à chaque série.
            releve.route = trace(graine: rang + 1, km: km)
            // La plus récente porte une note de réalisation, pour que le résumé photographié
            // (`--resume`) montre la carte. Ses 43 minutes, réparties comme une vraie sortie
            // d'endurance : surtout dans la fourchette, un départ un peu rapide, une côte.
            if rang == 0 {
                releve.realisation = Realisation(secondesDansLaCible: 2_280, secondesTropVite: 240,
                                                 secondesTropLent: 60, secondesNonCourues: 0,
                                                 cibleSecParKm: 320)
            }
            return releve
        }
    }
}
#endif
