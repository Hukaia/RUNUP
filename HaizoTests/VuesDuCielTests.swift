import XCTest
@testable import Haizo

/// Les images vues du ciel (deuxième passe). Voir `VuesDuCiel`.
final class VuesDuCielTests: XCTestCase {

    /// Le nom du fichier en cache est stable d'un lancement à l'autre : `hashValue` ne l'est pas,
    /// et un cache qui change de nom à chaque lancement ne sert à rien.
    func testLEmpreinteEstStableEtDistingue() {
        XCTAssertEqual(VuesDuCiel.empreinte("ville|Lyon, France|430x380"),
                       VuesDuCiel.empreinte("ville|Lyon, France|430x380"))
        XCTAssertNotEqual(VuesDuCiel.empreinte("ville|Lyon, France|430x380"),
                          VuesDuCiel.empreinte("ville|Lyon, France|430x381"))
        // FNV-1a de la chaîne vide : la valeur de départ, connue.
        XCTAssertEqual(VuesDuCiel.empreinte(""), "cbf29ce484222325")
        XCTAssertTrue(VuesDuCiel.empreinte("é / ?").allSatisfy { $0.isHexDigit }, "rien d'interdit dans un nom de fichier")
    }
}
