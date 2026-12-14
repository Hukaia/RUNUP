import XCTest
@testable import Haizo

/// LE MATÉRIEL HYROX (refonte du 14 décembre, deuxième lot) : ce qui remplace une station qu'on n'a
/// pas. Une station remplacée à tort (un sled « remplacé » dans une salle équipée) enlèverait le vrai
/// geste à qui l'a ; une station oubliée laisserait une séance impossible à qui ne l'a pas.
final class MaterielHyroxTests: XCTestCase {

    private let stations = ProgrammeHyrox.Station.allCases

    func testUneSalleEquipeeGardeLesVraiesStations() {
        for station in stations {
            XCTAssertNil(station.remplacement(.salleHyrox), "\(station)")
            XCTAssertEqual(station.nom(.salleHyrox), station.nom)
        }
    }

    /// Une salle classique a un rameur, des kettlebells et une balle : elle n'a ni SkiErg, ni sled, ni sac.
    func testUneSalleClassiqueRemplaceCeQuElleNAPas() {
        let remplacees = Set(stations.filter { $0.remplacement(.salleClassique) != nil })
        XCTAssertEqual(remplacees, [.skiErg, .sledPush, .sledPull, .fentesSandbag])
    }

    /// À la maison, tout est remplacé sauf les burpee broad jumps, qui ne demandent rien.
    func testALaMaisonToutEstRemplaceSaufLesBurpees() {
        let gardees = stations.filter { $0.remplacement(.maison) == nil }
        XCTAssertEqual(gardees, [.burpeeBroadJumps])
        for station in stations where station != .burpeeBroadJumps {
            let r = station.remplacement(.maison)
            XCTAssertNotNil(r, "\(station)")
            XCTAssertFalse(r?.nom.isEmpty ?? true, "\(station)")
            XCTAssertFalse(r?.consigne.isEmpty ?? true, "\(station)")
        }
    }

    /// LA QUANTITÉ SE TRADUIT : les allers d'un sled en mètres de fentes, un ergomètre en secondes, un
    /// sled pull en tirages par bras. Les nombres seuls sont vérifiés : le texte suit la langue.
    func testLaQuantiteSeTraduitPourLeRemplacement() {
        // Deux allers de sled push : 25 m de fentes marchées.
        XCTAssertTrue(ProgrammeHyrox.Station.sledPush.texte(quantite: 2, materiel: .maison).hasPrefix("25"))
        // 250 m de SkiErg (0,27 s par mètre) : 70 s de tirages à l'élastique.
        XCTAssertTrue(ProgrammeHyrox.Station.skiErg.texte(quantite: 250, materiel: .maison).hasPrefix("70"))
        // Deux allers de sled pull : vingt tirages par bras.
        XCTAssertTrue(ProgrammeHyrox.Station.sledPull.texte(quantite: 2, materiel: .salleClassique).hasPrefix("20"))
        // Une station gardée garde sa quantité.
        XCTAssertEqual(ProgrammeHyrox.Station.wallBalls.texte(quantite: 25, materiel: .salleClassique),
                       ProgrammeHyrox.Station.wallBalls.texte(quantite: 25))
        // Jamais moins de quinze secondes, même pour une toute petite quantité.
        XCTAssertTrue(ProgrammeHyrox.Station.rameur.texte(quantite: 10, materiel: .maison).hasPrefix("15"))
    }

    /// SANS RÉPONSE, LA SALLE ÉQUIPÉE : c'est ce que le programme prescrivait jusque-là, et on ne devine pas.
    func testSansReponseLeProgrammeResteCeluiDUneSalleEquipee() {
        let profil = UserProfile(name: "Test")
        XCTAssertNil(profil.hyroxMateriel)
        XCTAssertEqual(MaterielHyrox.du(profil), .salleHyrox)
        profil.hyroxMateriel = MaterielHyrox.maison.rawValue
        XCTAssertEqual(MaterielHyrox.du(profil), .maison)
        profil.hyroxMateriel = "garage"
        XCTAssertEqual(MaterielHyrox.du(profil), .salleHyrox, "une valeur inconnue ne casse rien")
    }

    func testChaqueMaterielADitCeQuIlEst() {
        for m in MaterielHyrox.allCases {
            XCTAssertFalse(m.titre.isEmpty)
            XCTAssertFalse(m.precision.isEmpty)
        }
        XCTAssertEqual(Set(MaterielHyrox.allCases.map(\.titre)).count, 3)
    }
}
