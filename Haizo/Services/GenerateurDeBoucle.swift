import Foundation
import MapKit

/// La boucle par les rues : trois itinéraires piétons d'Apple Plans (départ → A, A → B, B →
/// départ) mis bout à bout. La géométrie est dans `BoucleGeneree`.
enum GenerateurDeBoucle {

    struct Boucle {
        let coordonnees: [CLLocationCoordinate2D]
        let distanceKm: Double
    }

    enum Echec: Error { case aucunItineraire }

    /// Une boucle d'environ `distanceKm` au cap donné : un premier essai, puis un second au rayon
    /// corrigé s'il tombe à plus de 15 %. Le plus proche des deux est rendu.
    static func boucle(depart: CLLocationCoordinate2D, distanceKm: Double, cap: Double) async throws -> Boucle {
        let premier = try await essai(depart: depart, rayon: BoucleGeneree.rayon(distanceKm: distanceKm), cap: cap)
        if BoucleGeneree.estAcceptable(obtenuKm: premier.distanceKm, cibleKm: distanceKm) { return premier }
        let rayon = BoucleGeneree.rayonCorrige(BoucleGeneree.rayon(distanceKm: distanceKm),
                                               obtenuKm: premier.distanceKm, cibleKm: distanceKm)
        guard let second = try? await essai(depart: depart, rayon: rayon, cap: cap) else { return premier }
        return abs(second.distanceKm - distanceKm) < abs(premier.distanceKm - distanceKm) ? second : premier
    }

    private static func essai(depart: CLLocationCoordinate2D, rayon: Double, cap: Double) async throws -> Boucle {
        let points = BoucleGeneree.pointsDePassage(depart: (lat: depart.latitude, lng: depart.longitude),
                                                   rayon: rayon, cap: cap)
            .map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
        let etapes = [depart] + points + [depart]
        var coordonnees: [CLLocationCoordinate2D] = []
        var metres: Double = 0
        for i in 0..<(etapes.count - 1) {
            let demande = MKDirections.Request()
            demande.source = MKMapItem(placemark: MKPlacemark(coordinate: etapes[i]))
            demande.destination = MKMapItem(placemark: MKPlacemark(coordinate: etapes[i + 1]))
            demande.transportType = .walking
            let reponse = try await MKDirections(request: demande).calculate()
            guard let route = reponse.routes.first else { throw Echec.aucunItineraire }
            metres += route.distance
            let polyline = route.polyline
            var morceau = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: polyline.pointCount)
            polyline.getCoordinates(&morceau, range: NSRange(location: 0, length: polyline.pointCount))
            // Le premier point d'un tronçon est le dernier du précédent : on ne le double pas.
            coordonnees += coordonnees.isEmpty ? morceau : Array(morceau.dropFirst())
        }
        guard coordonnees.count > 1 else { throw Echec.aucunItineraire }
        return Boucle(coordonnees: coordonnees, distanceKm: metres / 1_000)
    }
}
