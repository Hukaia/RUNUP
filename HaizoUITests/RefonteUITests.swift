import XCTest

/// LES CAPTURES DE LA REFONTE — vite, et sur un écran de la taille du canvas.
///
/// # POURQUOI PAS `CapturesUITests`
///
/// Cette chaîne-là photographie trente écrans dans trois langues et deux thèmes, compose la fiche
/// App Store et filme l'aperçu : soixante-dix minutes. La refonte, elle, demande de comparer UN
/// écran à sa référence, de corriger, et de recommencer — « tu ne passes au suivant que sans écart
/// visible ». À soixante-dix minutes le tour, la méthode ne tient pas.
///
/// Ce fichier ne fait que ça : ouvrir l'app sur ce qu'on lui demande, photographier, écrire le
/// PNG. `refonte.yml` le lance seul, sur un simulateur de 390 points de large — la largeur des
/// artboards du canvas — pour que la capture et la référence se superposent sans mise à l'échelle.
///
/// Comme sa grande sœur, il touche par coordonnées et n'interroge jamais l'arbre d'accessibilité.
final class RefonteUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// La planche de l'étape 1 : jetons et composants de base, six pages. Voir `PlancheView`.
    ///
    /// `Haizo_REFONTE` : la grande campagne lance toute la cible sans filtre, donc aussi cette
    /// classe. Sans ce drapeau, que seul `refonte.yml` pose, le test se saute — sinon chaque
    /// passe de la campagne paierait six lancements pour des images qu'elle ne publie pas.
    func test01Planche() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        for page in 1...6 {
            prendre("planche-\(page)", arguments: ["--planche=\(page)"])
        }
    }

    /// L'ACCUEIL, avec la graine des captures : le haut, puis le bas.
    ///
    /// Le canvas fait 1 400 points de haut ; l'écran en fait 844. Le haut (la séance du jour, les
    /// quatre actions) se compare au haut de la référence ; le bas (le coach, la suite, Explorer,
    /// les dernières sorties) après un glissement. `--ecran=prog` : l'accueil, dont la valeur
    /// brute reste celle de l'ancien onglet « Prog ».
    func test02Accueil() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=prog"])
        photographier("accueil", app: app)
        defiler(app)
        photographier("accueil-bas", app: app)
        app.terminate()
    }

    /// « TA SEMAINE » : le jour d'aujourd'hui, un glissement vers le jour suivant, puis le bas de la
    /// feuille.
    ///
    /// Le « maintenant » de la graine est un dimanche : la capture montre donc la carte du
    /// dimanche, et la référence celle du mardi. Le glissement ramène la carte voisine, pour
    /// comparer la même position. Par coordonnées, comme tout ce fichier.
    func test03Plan() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=plan"])
        photographier("plan", app: app)

        let depart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        let arrivee = app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        depart.press(forDuration: 0.1, thenDragTo: arrivee)
        Thread.sleep(forTimeInterval: 1.0)
        photographier("plan-glisse", app: app)

        defiler(app)
        photographier("plan-bas", app: app)
        app.terminate()
    }

    /// LE COACH : l'écran ouvert, puis la barre — l'entrée « Aujourd'hui » ramène à l'accueil.
    func test05Coach() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=coach"])
        photographier("coach", app: app)
        // La première entrée de la barre flottante : 79 pt de 390, à 786 pt de 844.
        toucherEtComparer(app, "coach-barre", dx: 0.203, dy: 0.931,
                          attendu: "l'entrée « Aujourd'hui » de la barre doit ramener à l'accueil")
        app.terminate()
    }

    /// LES STATS : le haut, le bas, puis deux gestes — une autre période (« 3 mois »), et
    /// « Historique ». L'image doit changer après chacun.
    func test06Stats() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=stats"])
        photographier("stats", app: app)
        let avant = app.screenshot().pngRepresentation
        let periode = app.buttons["3 mois"]
        XCTAssertTrue(periode.waitForExistence(timeout: 5), "les périodes doivent exister")
        periode.tap()
        Thread.sleep(forTimeInterval: 1.0)
        photographier("stats-3-mois", app: app)
        XCTAssertNotEqual(avant, app.screenshot().pngRepresentation,
                          "« 3 mois » doit changer le total et la courbe")
        defiler(app)
        photographier("stats-bas", app: app)
        app.terminate()

        let historique = lancer(arguments: ["--ecran=stats"])
        let bouton = historique.buttons["Historique"]
        XCTAssertTrue(bouton.waitForExistence(timeout: 5), "« Historique » doit exister")
        let avantHistorique = historique.screenshot().pngRepresentation
        bouton.tap()
        Thread.sleep(forTimeInterval: 1.5)
        photographier("stats-historique", app: historique)
        XCTAssertNotEqual(avantHistorique, historique.screenshot().pngRepresentation,
                          "« Historique » doit ouvrir l'historique")
        historique.terminate()
    }

    /// LE CLUB ET SON FIL : le haut, le bas, puis un filtre (« Amis ») — l'image doit changer.
    func test07Club() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=fil"])
        photographier("club", app: app)
        let avant = app.screenshot().pngRepresentation
        let filtre = app.buttons["Amis"]
        XCTAssertTrue(filtre.waitForExistence(timeout: 5), "les filtres du fil doivent exister")
        filtre.tap()
        Thread.sleep(forTimeInterval: 1.0)
        photographier("club-amis", app: app)
        XCTAssertNotEqual(avant, app.screenshot().pngRepresentation, "« Amis » doit changer le filtre choisi")
        defiler(app)
        photographier("club-bas", app: app)
        app.terminate()
    }

    /// LE PROFIL : le haut, le bas, puis le bouton des réglages — l'image doit changer (la feuille
    /// s'ouvre).
    func test08Profil() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=profile"])
        photographier("profil", app: app)
        defiler(app)
        photographier("profil-bas", app: app)
        app.terminate()

        let reglages = lancer(arguments: ["--ecran=profile"])
        let avant = reglages.screenshot().pngRepresentation
        let bouton = reglages.buttons["Réglages"]
        XCTAssertTrue(bouton.waitForExistence(timeout: 5), "le bouton des réglages doit exister")
        bouton.tap()
        Thread.sleep(forTimeInterval: 1.5)
        photographier("profil-reglages", app: reglages)
        defiler(reglages)
        photographier("profil-reglages-bas", app: reglages)
        XCTAssertNotEqual(avant, reglages.screenshot().pngRepresentation, "« Réglages » doit ouvrir la feuille")
        reglages.terminate()
        // Les feuilles que l'état de l'app suffit à présenter : `--feuille=<nom>`.
        for nom in ["deplacer", "journal", "programme", "notifications", "objectif"] {
            let feuille = lancer(arguments: ["--ecran=prog", "--feuille=\(nom)"])
            photographier("feuille-\(nom)", app: feuille)
            feuille.terminate()
        }
        // Les deux pages entières qui n'avaient pas encore été refaites.
        for (ecran, nom) in [("rings", "journee"), ("race", "objectif-course")] {
            let page = lancer(arguments: ["--ecran=\(ecran)"])
            photographier(nom, app: page)
            page.terminate()
        }
    }

    /// L'ÉCRAN DE COURSE : le décompte d'abord, puis la course (sans GPS en simulateur : la distance
    /// reste à zéro et le bandeau de recherche du signal est à l'écran), puis la pause, dont l'image doit
    /// changer.
    func test09Course() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=live", "--encours"], attente: 1.0)
        photographier("course-decompte", app: app)
        Thread.sleep(forTimeInterval: 5.0)
        photographier("course", app: app)
        let pause = app.buttons["Mettre en pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5), "la pause doit exister une fois le décompte passé")
        let avant = app.screenshot().pngRepresentation
        pause.tap()
        Thread.sleep(forTimeInterval: 1.5)
        photographier("course-pause", app: app)
        XCTAssertNotEqual(avant, app.screenshot().pngRepresentation, "la pause doit changer l'écran")
        app.terminate()
    }

    /// LE RÉSUMÉ de la dernière sortie (la graine en pose une) : le haut, puis le bas.
    func test10Resume() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=recap", "--resume"])
        photographier("resume", app: app)
        defiler(app)
        photographier("resume-bas", app: app)
        app.terminate()
    }

    /// LES CATÉGORIES DE L'ACCUEIL MÈNENT À CE QU'ELLES NOMMENT. Les cinq ouvraient le hub du Club ;
    /// « Trail » ouvre maintenant Explorer sur les courses de trail, « Clubs » sur les clubs à rejoindre.
    func test10CategoriesDeLAccueil() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        for (categorie, nom) in [("Trail", "accueil-vers-trail"), ("Triathlon", "accueil-vers-triathlon")] {
            let app = lancer(arguments: ["--ecran=prog"])
            let bouton = app.buttons[categorie].firstMatch
            XCTAssertTrue(bouton.waitForExistence(timeout: 5), "la catégorie « \(categorie) » doit être sur l'accueil")
            bouton.tap()
            // Le filtre « Pour toi » n'existe que sur Explorer : c'est lui qui prouve où l'on est arrivé.
            XCTAssertTrue(app.buttons["Pour toi"].waitForExistence(timeout: 5),
                          "« \(categorie) » doit ouvrir Explorer, pas le hub du Club")
            Thread.sleep(forTimeInterval: 1.0)
            photographier(nom, app: app)
            app.terminate()
        }
    }

    /// EXPLORER (la graine pose deux itinéraires, quatre courses, trois clubs) : « Pour toi », puis le
    /// filtre « Trail » et le filtre « Clubs », dont l'image doit changer.
    func test11Explorer() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=explorer"])
        photographier("explorer", app: app)
        // « POUR TOI » DESCEND PLUS BAS QUE L'ÉCRAN depuis le 29 décembre (courses de sa distance,
        // clubs, dossards) : le bas se photographie aussi, puis on remonte aux filtres.
        app.swipeUp()
        Thread.sleep(forTimeInterval: 0.6)
        photographier("explorer-bas", app: app)
        app.swipeDown()
        app.swipeDown()
        Thread.sleep(forTimeInterval: 0.6)
        let avant = app.screenshot().pngRepresentation
        let trail = app.buttons["Trail"]
        XCTAssertTrue(trail.waitForExistence(timeout: 5), "les filtres d'Explorer doivent exister")
        trail.tap()
        Thread.sleep(forTimeInterval: 1.0)
        photographier("explorer-trail", app: app)
        XCTAssertNotEqual(avant, app.screenshot().pngRepresentation, "« Trail » doit changer le contenu")
        // « Triathlon » et non plus « Clubs » : les clubs sont passés sixièmes, hors de l'écran à
        // l'arrivée, et se rejoignent désormais depuis la Communauté.
        let triathlon = app.buttons["Triathlon"]
        triathlon.tap()
        Thread.sleep(forTimeInterval: 1.0)
        photographier("explorer-triathlon", app: app)
        app.terminate()

        // Loin de tout itinéraire publié : la page ouvre sur la boucle à créer, pas sur une phrase.
        let seule = lancer(arguments: ["--ecran=explorer", "--sans-itineraire"])
        XCTAssertTrue(seule.buttons["Créer une boucle"].waitForExistence(timeout: 5),
                      "sans itinéraire, « Pour toi » doit proposer une boucle")
        photographier("explorer-sans-itineraire", app: seule)
        seule.terminate()
    }

    /// LE HUB DU CLUB : le club, les amis, les itinéraires, les courses. Chaque capture porte le même
    /// nom avant et après la refonte, pour que le relevé « avant / après » se lise image à image.
    func test12HubDuClub() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        for (nom, drapeaux) in [("hub-club", [String]()), ("hub-amis", ["--amis"]),
                                ("hub-itineraires", ["--itineraires"]), ("hub-courses", ["--courses"])] {
            let app = lancer(arguments: ["--ecran=club"] + drapeaux)
            photographier(nom, app: app)
            defiler(app)
            photographier("\(nom)-bas", app: app)
            app.terminate()
        }
    }

    /// AUTOUR DE LA COURSE : la page d'une course, la page d'une sortie, l'historique, le récap
    /// hebdomadaire, les chaussures, la carte de chaleur.
    func test13AutourDeLaCourse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let cas: [(String, [String])] = [
            ("page-course", ["--ecran=club", "--course", "--courses"]),
            ("page-sortie", ["--ecran=club", "--sortie"]),
            ("historique", ["--ecran=history"]),
            ("recap-hebdo", ["--ecran=weeklyRecap"]),
            ("chaussures", ["--ecran=shoes"]),
            ("carte-de-chaleur", ["--ecran=heatmap"]),
        ]
        for (nom, arguments) in cas {
            let app = lancer(arguments: arguments)
            photographier(nom, app: app)
            defiler(app)
            photographier("\(nom)-bas", app: app)
            app.terminate()
        }
    }

    /// L'ENTRÉE DANS L'APP : l'inscription (aucune graine) et le mur d'abonnement.
    func test14Entree() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let inscription = lancer(arguments: ["--ecran=prog", "--inscription"])
        photographier("inscription-1", app: inscription)
        // Le nom d'abord : sans lui, « Continuer » reste éteint.
        let champs = inscription.textFields
        XCTAssertTrue(champs.firstMatch.waitForExistence(timeout: 5), "les champs du nom doivent exister")
        champs.element(boundBy: 0).tap()
        champs.element(boundBy: 0).typeText("Nina")
        champs.element(boundBy: 1).tap()
        champs.element(boundBy: 1).typeText("Moreau")
        photographier("inscription-nom", app: inscription)
        inscription.buttons["Continuer"].tap()
        Thread.sleep(forTimeInterval: 1.0)
        photographier("inscription-objectif", app: inscription)
        for (reponse, nom) in [("Progresser", "inscription-2"), ("4 jours", "inscription-3"),
                               ("Intermédiaire", "inscription-statistiques"),
                               ("Oui, partager", "inscription-compte")] {
            let ligne = inscription.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", reponse)).firstMatch
            XCTAssertTrue(ligne.waitForExistence(timeout: 5), "la réponse « \(reponse) » doit exister")
            ligne.tap()
            let continuer = inscription.buttons["Continuer"]
            XCTAssertTrue(continuer.waitForExistence(timeout: 5), "« Continuer » doit exister")
            continuer.tap()
            Thread.sleep(forTimeInterval: 1.0)
            photographier(nom, app: inscription)
        }
        inscription.terminate()
        let abonnement = lancer(arguments: ["--ecran=prog", "--paywall"])
        photographier("paywall", app: abonnement)
        abonnement.terminate()
    }

    /// LES FEUILLES : celles qu'un lancement sait ouvrir (la séance du jour, les réglages).
    func test15Feuilles() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let seance = lancer(arguments: ["--ecran=prog", "--seance"])
        photographier("feuille-seance", app: seance)
        seance.terminate()
        let reglages = lancer(arguments: ["--ecran=profile", "--reglages"])
        photographier("feuille-reglages", app: reglages)
        reglages.terminate()
    }

    /// LE PROGRAMME HYROX : la semaine que le moteur génère (écran du plan), puis la fiche d'une séance de
    /// station au bloc de base, de station au bloc spécifique, et des quatre travaux complémentaires.
    /// Photographié pour que le contenu soit vu, pas jugé de mémoire.
    func test18Hyrox() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let plan = lancer(arguments: ["--ecran=plan", "--hyrox=semaine"])
        photographier("hyrox-plan", app: plan)
        plan.terminate()
        // Une fiche par sorte de séance du programme, à des paliers qui montrent la progression :
        // la même station au début du bloc de base et à la fin du spécifique, la course compromise à
        // trois moments, le fractionné, la simulation, un travail complémentaire.
        let fiches: [(String, String, [String])] = [
            ("hyrox-fiche-fractionne", "hyrox_intervalles", []),
            ("hyrox-fiche-sled-push-base", "hyrox_station_sled_push", []),
            ("hyrox-fiche-sled-push-specifique", "hyrox_station_sled_push", ["--phase=specifique", "--palier=2"]),
            ("hyrox-fiche-wall-balls", "hyrox_station_wall_balls", ["--phase=specifique", "--palier=1"]),
            ("hyrox-fiche-compromise-base", "hyrox_course_compromise", ["--palier=1"]),
            ("hyrox-fiche-compromise-specifique", "hyrox_course_compromise", ["--phase=specifique", "--palier=1"]),
            ("hyrox-fiche-compromise-affutage", "hyrox_course_compromise", ["--phase=affutage"]),
            ("hyrox-fiche-simulation", "hyrox_simulation", ["--phase=specifique", "--palier=2"]),
            ("hyrox-fiche-force-jambes", "hyrox_force_jambes", []),
        ]
        for (nom, kind, drapeaux) in fiches {
            let app = lancer(arguments: ["--ecran=prog", "--seance", "--hyrox=\(kind)"] + drapeaux)
            photographier(nom, app: app)
            defiler(app)
            photographier("\(nom)-bas", app: app)
            app.terminate()
        }
    }

    /// LA FEUILLE DU DÉBRIEF : « Donner mon ressenti », sur le résumé de la dernière sortie (la graine
    /// en pose une). Elle s'ouvre à mi-hauteur ; un glissement la tire à sa hauteur pleine, pour voir
    /// l'effort ressenti en entier puis ce que ça change. L'image doit changer au toucher.
    func test16FeuilleDuDebrief() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")
        let app = lancer(arguments: ["--ecran=recap", "--resume"])
        let ressenti = app.buttons["recap-ressenti"]
        XCTAssertTrue(ressenti.waitForExistence(timeout: 5), "« Donner mon ressenti » doit exister")
        let avant = app.screenshot().pngRepresentation
        ressenti.tap()
        Thread.sleep(forTimeInterval: 1.5)
        photographier("feuille-debrief", app: app)
        XCTAssertNotEqual(avant, app.screenshot().pngRepresentation, "« Donner mon ressenti » doit ouvrir la feuille")
        let depart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        let arrivee = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        depart.press(forDuration: 0.1, thenDragTo: arrivee)
        Thread.sleep(forTimeInterval: 1.0)
        photographier("feuille-debrief-bas", app: app)
        app.terminate()
    }

    /// LES BOUTONS RÉPONDENT-ILS ? Un lancement par geste, et pour chacun : l'image change-t-elle ?
    ///
    /// C'est le test de non-régression d'un défaut qui a coûté une journée : sur l'Accueil et le
    /// Plan refaits, les boutons existaient, étaient touchables, leur action partait — et l'écran
    /// ne changeait pas. L'arbre d'accessibilité ne disait rien de juste (il ne reflétait pas
    /// l'image), le journal de l'app non plus : seule la comparaison des octets de la capture
    /// avant et après le geste dit si l'écran a vraiment bougé. La cause était la lecture de la
    /// zone sûre de la fenêtre dans `HZEspace.haut` ; voir son commentaire.
    ///
    /// Un témoin d'abord : deux captures sans rien toucher doivent être identiques, sinon la
    /// comparaison ne prouve rien.
    func test04Touches() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["Haizo_REFONTE"] != nil,
                          "réservé à refonte.yml")

        // 1. La recherche de l'accueil mène à Explorer : l'écran change de contenu.
        let accueil = lancer(arguments: ["--ecran=prog"])
        verifierQuEcranFixe(accueil, "accueil")
        toucherEtComparer(accueil, "accueil-recherche", dx: 0.5, dy: 0.095,
                          attendu: "la recherche de l'accueil doit ouvrir Explorer")
        accueil.terminate()

        // 2. Le retour du plan mène à l'accueil.
        //
        // L'ÉCRAN DOIT ÊTRE POSÉ AVANT L'APPUI, sinon la comparaison passe pour une mauvaise
        // raison. Le 23 novembre (Refonte 93), la capture d'après montrait encore le Plan, à
        // l'identique de `plan.png`, et le test était vert : l'image d'avant avait été prise sur
        // une machine lente, pendant que l'écran finissait de s'installer, donc « différente »
        // sans que le retour ait rien fait. Le témoin d'immobilité ferme cette porte.
        let retour = lancer(arguments: ["--ecran=plan"])
        verifierQuEcranFixe(retour, "plan")
        toucherEtComparer(retour, "plan-retour", dx: 0.1, dy: 0.095,
                          attendu: "le retour du plan doit ramener à l'accueil")
        retour.terminate()

        // 3. La carte du jour ouvre la feuille de la séance.
        let carte = lancer(arguments: ["--ecran=plan"])
        verifierQuEcranFixe(carte, "plan")
        toucherEtComparer(carte, "plan-carte", dx: 0.5, dy: 0.5,
                          attendu: "la carte du jour doit ouvrir le détail de la séance")
        carte.terminate()

        // 4. Le jeudi de la rangée change le jour affiché.
        let jeudi = lancer(arguments: ["--ecran=plan"])
        verifierQuEcranFixe(jeudi, "plan")
        let avant = jeudi.screenshot().pngRepresentation
        let bouton = jeudi.buttons["rangee-des-jours-3"]
        XCTAssertTrue(bouton.waitForExistence(timeout: 5), "la rangée des jours doit exister")
        bouton.tap()
        Thread.sleep(forTimeInterval: 1.5)
        photographier("plan-jeudi", app: jeudi)
        XCTAssertNotEqual(avant, jeudi.screenshot().pngRepresentation,
                          "le jeudi de la rangée doit changer la carte et la pastille")

        // 5. La carte d'un autre jour, au premier plan, ouvre la fiche de SA séance. Elle ne
        //    faisait rien : seule la séance du jour avait une fiche.
        //
        //    VENDREDI ET NON JEUDI : dans la semaine de démonstration, jeudi est un jour de repos,
        //    et un repos n'a pas de fiche (c'est voulu). Le premier essai touchait jeudi, et a
        //    échoué pour cette seule raison.
        let vendredi = jeudi.buttons["rangee-des-jours-4"]
        XCTAssertTrue(vendredi.waitForExistence(timeout: 5), "la rangée des jours doit exister")
        vendredi.tap()
        Thread.sleep(forTimeInterval: 1.5)
        let avantLaFiche = jeudi.screenshot().pngRepresentation
        jeudi.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 1.5)
        photographier("touche-plan-carte-vendredi", app: jeudi)
        XCTAssertNotEqual(avantLaFiche, jeudi.screenshot().pngRepresentation,
                          "la carte de vendredi doit ouvrir la fiche de sa séance")
        jeudi.terminate()
    }

    /// Deux captures à une seconde d'écart, sans rien toucher : identiques, ou la comparaison
    /// avant/après d'un geste ne prouve rien.
    private func verifierQuEcranFixe(_ app: XCUIApplication, _ nom: String) {
        let premiere = app.screenshot().pngRepresentation
        Thread.sleep(forTimeInterval: 1.0)
        XCTAssertEqual(premiere, app.screenshot().pngRepresentation,
                       "l'écran « \(nom) » n'est pas stable : la comparaison ne prouve rien")
    }

    /// Touche, ATTEND QUE L'ÉCRAN AIT CHANGÉ, puis photographie.
    ///
    /// Il attendait une seconde et demie fixe. Deux campagnes (93 et 95) ont photographié le Plan
    /// après l'appui sur son retour, et le test passait quand même : la vérification, faite juste
    /// APRÈS la photo, voyait déjà l'accueil. Le retour marchait, la machine était lente, et la
    /// photo montrait un défaut qui n'existait pas. On attend donc le changement (six secondes au
    /// plus), on laisse la transition se poser, et seulement alors on photographie.
    private func toucherEtComparer(_ app: XCUIApplication, _ nom: String, dx: CGFloat, dy: CGFloat,
                                   attendu: String) {
        let avant = app.screenshot().pngRepresentation
        app.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: dy)).tap()
        let limite = Date().addingTimeInterval(6)
        var apres = app.screenshot().pngRepresentation
        while apres == avant && Date() < limite {
            Thread.sleep(forTimeInterval: 0.25)
            apres = app.screenshot().pngRepresentation
        }
        XCTAssertNotEqual(avant, apres, attendu)
        Thread.sleep(forTimeInterval: 1.0)
        photographier("touche-\(nom)", app: app)
    }

    private func prendre(_ nom: String, arguments: [String], attente: TimeInterval = 2.0) {
        let app = lancer(arguments: arguments, attente: attente)
        photographier(nom, app: app)
        app.terminate()
    }

    private func lancer(arguments: [String], attente: TimeInterval = 2.0) -> XCUIApplication {
        let app = XCUIApplication()
        // `--captures` même pour la planche, qui ne lit aucune donnée : c'est ce drapeau qui coupe
        // Santé, et la construction non signée d'un simulateur plante au premier appel HealthKit.
        app.launchArguments = ["--captures", "--clair"] + arguments
        if let langue = ProcessInfo.processInfo.environment["Haizo_LANG"] {
            app.launchArguments += ["-AppleLanguages", "(\(langue))", "-AppleLocale", langue]
        }
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 30)
        Thread.sleep(forTimeInterval: attente)
        return app
    }

    /// Un glissement vers le haut, par coordonnées — la page défile jusqu'au bout.
    private func defiler(_ app: XCUIApplication) {
        let depart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        let arrivee = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05))
        depart.press(forDuration: 0.1, thenDragTo: arrivee)
        depart.press(forDuration: 0.1, thenDragTo: arrivee)
        Thread.sleep(forTimeInterval: 1.0)
    }

    private func photographier(_ nom: String, app: XCUIApplication) {
        let capture = XCUIScreen.main.screenshot()
        let piece = XCTAttachment(screenshot: capture)
        piece.name = nom
        piece.lifetime = .keepAlways
        add(piece)

        if let dossier = ProcessInfo.processInfo.environment["Haizo_CAPTURES_DIR"] {
            let url = URL(fileURLWithPath: dossier).appendingPathComponent("\(nom).png")
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                        withIntermediateDirectories: true)
                try capture.pngRepresentation.write(to: url)
            } catch {
                XCTFail("capture non écrite sur l'hôte : \(error)")
            }
        }
    }
}
