import XCTest
@testable import Haizo

/// Ce qu'une sortie emporte sur Strava (voir `StravaPartage`). Le serveur a son propre banc, face à
/// un faux Strava strict (tests/stravaPartage.test.js).
final class StravaPartageTests: XCTestCase {

    private let depart = Date(timeIntervalSince1970: 1_797_758_100) // 20 décembre 2026, 9 h 15 UTC

    private func sortie(points: [RunRecord.RoutePoint] = [], discipline: Discipline = .run) -> RunRecord {
        let r = RunRecord(date: depart, title: "Footing tranquille", distanceKm: 7.2, durationSeconds: 2_400,
                          avgPace: "5:33", avgHeartRate: 150, kcal: 480, route: points,
                          sessionKind: .easyFooting, discipline: discipline)
        return r
    }

    func testLaDescriptionDitLeNombreDEncouragementsJamaisLesPrenoms() {
        let texte = StravaPartage.description(titre: "Footing", seanceDuPlan: true, semainesTenues: 3,
                                              semaineTenue: true, encouragements: ["Inès", "Tom"])
        XCTAssertFalse(texte.contains("Inès"), "les prénoms des autres ne partent pas sur Strava")
        XCTAssertFalse(texte.contains("Tom"))
        XCTAssertTrue(texte.contains(String(localized: "Encouragements reçus en courant : \(2)")))
        XCTAssertTrue(texte.contains(String(localized: "Semaine tenue, \(3) d'affilée")))
        XCTAssertTrue(texte.contains(String(localized: "Séance du plan Haizo : \("Footing")")))
    }

    func testUneSortieLibreEtUneSemaineNonTenueDisentMoins() {
        let texte = StravaPartage.description(titre: "Course", seanceDuPlan: false, semainesTenues: 0,
                                              semaineTenue: false, encouragements: [])
        XCTAssertEqual(texte, String(localized: "Sortie enregistrée avec Haizo"))
        let premiere = StravaPartage.description(titre: "Course", seanceDuPlan: false, semainesTenues: 1,
                                                 semaineTenue: true, encouragements: [])
        XCTAssertTrue(premiere.hasSuffix(String(localized: "Semaine tenue")), "pas de série annoncée pour une seule semaine")
    }

    func testLeSportAuSensDeStrava() {
        XCTAssertEqual(StravaPartage.sport(.run), "Run")
        XCTAssertEqual(StravaPartage.sport(.trail), "TrailRun")
        XCTAssertEqual(StravaPartage.sport(.bike), "Ride")
        XCTAssertEqual(StravaPartage.sport(.swim), "Swim")
    }

    func testLHeureLocaleEstCelleDeLHorlogeSansFuseau() throws {
        let paris = try XCTUnwrap(TimeZone(identifier: "Europe/Paris"))
        XCTAssertEqual(StravaPartage.heureLocale(depart, fuseau: paris), "2026-12-20T10:15:00")
    }

    func testLeGPXNePartQueSiChaquePointPorteSonHeure() throws {
        let horodates = [RunRecord.RoutePoint(lat: 48.85, lng: 2.35, altitude: 35, time: depart),
                         RunRecord.RoutePoint(lat: 48.86, lng: 2.36, time: depart.addingTimeInterval(5))]
        let avec = StravaPartage.envoi(sortie(points: horodates), description: "x")
        let gpx = try XCTUnwrap(avec["gpx"] as? String)
        XCTAssertTrue(gpx.contains("<time>2026-12-20T09:15:00Z</time>"))
        XCTAssertTrue(gpx.contains("<ele>35.0</ele>"))

        var unSansHeure = horodates
        unSansHeure[1].time = nil
        XCTAssertNil(StravaPartage.envoi(sortie(points: unSansHeure), description: "x")["gpx"],
                     "un seul point sans heure : activité manuelle, jamais des heures inventées")
        XCTAssertNil(StravaPartage.envoi(sortie(), description: "x")["gpx"])
    }

    func testLEnvoiPorteCeQueLeServeurVerifie() {
        let corps = StravaPartage.envoi(sortie(discipline: .trail), description: "Séance")
        XCTAssertEqual(corps["sport"] as? String, "TrailRun")
        XCTAssertEqual(corps["dureeSecondes"] as? Int, 2_400)
        XCTAssertEqual(corps["distanceMetres"] as? Int, 7_200)
        XCTAssertEqual(corps["idExterne"] as? String, "haizo-1797758100")
        XCTAssertEqual(corps["debut"] as? String, "2026-12-20T09:15:00Z")
        XCTAssertNil(corps["frequenceCardiaque"], "TÉMOIN : rien d'autre que ce qui est listé")
        XCTAssertEqual(Set(corps.keys), ["nom", "description", "sport", "debut", "debutLocal",
                                         "dureeSecondes", "distanceMetres", "idExterne"])
    }

    /// Tant que Strava n'a pas validé Haizo, la section n'existe que pour qui est déjà connecté
    /// (21 décembre 2026) : un examinateur d'Apple ne doit pas tomber sur la page d'erreur de
    /// Strava. Une personne connectée garde de quoi régler l'envoi et se déconnecter.
    func testStravaNeSeMontreQueConnecteOuOuvert() {
        XCTAssertFalse(EtatStrava(connecte: false, peutEnvoyer: false, ouverte: false).aMontrer)
        XCTAssertTrue(EtatStrava(connecte: false, peutEnvoyer: false, ouverte: true).aMontrer)
        XCTAssertTrue(EtatStrava(connecte: true, peutEnvoyer: true, ouverte: false).aMontrer)
        XCTAssertFalse(EtatStrava(connecte: false, peutEnvoyer: false).aMontrer,
                       "un serveur qui ne dit rien laisse la connexion fermée")
    }

    func testCeQuiPartToutSeul() {
        let connecte = EtatStrava(connecte: true, peutEnvoyer: true)
        XCTAssertTrue(StravaPartage.doitPartirSeule(sortie(), reglage: true, connexion: connecte))
        XCTAssertFalse(StravaPartage.doitPartirSeule(sortie(), reglage: false, connexion: connecte), "réglage éteint")
        XCTAssertFalse(StravaPartage.doitPartirSeule(sortie(), reglage: true,
                                                     connexion: EtatStrava(connecte: true, peutEnvoyer: false)))
        XCTAssertFalse(StravaPartage.doitPartirSeule(sortie(), reglage: true, connexion: nil))
        let importee = sortie()
        importee.stravaActivityId = 12
        XCTAssertFalse(StravaPartage.doitPartirSeule(importee, reglage: true, connexion: connecte),
                       "une sortie qui vient de Strava n'y retourne pas")
        let dejaPartie = sortie()
        dejaPartie.stravaEnvoyeeId = 34
        XCTAssertFalse(StravaPartage.doitPartirSeule(dejaPartie, reglage: true, connexion: connecte))
    }

    func testLeLienVersLActivite() {
        XCTAssertEqual(StravaPartage.lien(9001)?.absoluteString, "https://www.strava.com/activities/9001")
    }
}
