import CoreLocation
import MapKit
import UIKit

/// LES IMAGES VUES DU CIEL (deuxième passe, 14 décembre 2026).
///
/// Une course n'avait pas d'image : on ne peut ni acheter ni reprendre les photos des
/// organisateurs. Mais sa ville existe, vue du ciel, dans Apple Plans. Une sortie a un tracé, et le
/// quartier où l'on court a des rues. Ce service rend ces images sur le téléphone
/// (`MKMapSnapshotter`), les garde en cache, et ne les recalcule pas à chaque ouverture.
///
/// # Ce qui quitte le téléphone
///
/// Le nom d'une ville et son pays, pour la situer (`CLGeocoder`, Apple), et la zone de chaque
/// image, pour ses tuiles (Apple Plans) : c'est déjà ce que fait la carte d'une sortie. Jamais un
/// tracé : il est dessiné ensuite, ici. Le cache est dans le dossier des caches : iOS peut le vider,
/// l'image se refait alors à la demande.
enum VuesDuCiel {

    enum Fond {
        /// L'imagerie satellite, à plat.
        case ciel
        /// Le plan, éteint et sombre, sans lieux.
        case planSombre
    }

    struct Trace {
        let points: [CLLocationCoordinate2D]
        let couleur: UIColor
        let lisere: UIColor?
        let epaisseur: CGFloat
    }

    // MARK: - Une ville

    /// La ville vue du ciel, centrée sur son centre, sur quelques kilomètres. `nil` sans réseau,
    /// ou pour une ville introuvable : l'écran garde alors son motif.
    static func ville(_ ville: String, pays: String?, taille: CGSize) async -> UIImage? {
        let adresse = [ville, pays].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        guard !adresse.isEmpty else { return nil }
        let cle = "ville|\(adresse)|\(Int(taille.width))x\(Int(taille.height))"
        if let image = lireLeCache(cle) { return image }
        guard let centre = await situer(adresse) else { return nil }
        let region = MKCoordinateRegion(center: centre, latitudinalMeters: HZCiel.etendueDUneVille,
                                        longitudinalMeters: HZCiel.etendueDUneVille)
        return await rendre(cle: cle, region: region, taille: taille, fond: .ciel, traces: [], voile: 0)
    }

    // MARK: - Des tracés

    /// Un plan sombre cadré sur des tracés, et les tracés dessus. `cle` dit ce que l'image montre :
    /// la même clé rend la même image depuis le cache.
    ///
    /// `voile` assombrit le plan SOUS les tracés : derrière un texte blanc, le plan se tait et le
    /// tracé reste vif. C'est pour ça qu'il est dans l'image et pas posé par-dessus à l'écran.
    static func traces(_ traces: [Trace], taille: CGSize, cle: String, voile: CGFloat = 0) async -> UIImage? {
        if let image = lireLeCache(cle) { return image }
        let tous = traces.flatMap(\.points)
        guard tous.count > 1, let cadre = HZHub.cadre(de: tous) else { return nil }
        return await rendre(cle: cle, region: cadre, taille: taille, fond: .planSombre, traces: traces, voile: voile)
    }

    // MARK: - Le rendu

    private static func rendre(cle: String, region: MKCoordinateRegion, taille: CGSize, fond: Fond,
                               traces: [Trace], voile: CGFloat) async -> UIImage? {
        let options = MKMapSnapshotter.Options()
        options.region = region
        options.size = taille
        options.scale = HZCiel.echelle
        switch fond {
        case .ciel:
            options.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: .flat)
        case .planSombre:
            let configuration = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
            configuration.pointOfInterestFilter = .excludingAll
            options.preferredConfiguration = configuration
            options.traitCollection = UITraitCollection(userInterfaceStyle: .dark)
        }
        guard let instantane = try? await MKMapSnapshotter(options: options).start() else { return nil }

        let format = UIGraphicsImageRendererFormat()
        format.scale = HZCiel.echelle
        let image = UIGraphicsImageRenderer(size: taille, format: format).image { _ in
            instantane.image.draw(at: .zero)
            if voile > 0 {
                UIColor.black.withAlphaComponent(voile).setFill()
                UIRectFillUsingBlendMode(CGRect(origin: .zero, size: taille), .normal)
            }
            for trace in traces where trace.points.count > 1 {
                let chemin = UIBezierPath()
                for (rang, point) in trace.points.enumerated() {
                    let p = instantane.point(for: point)
                    if rang == 0 { chemin.move(to: p) } else { chemin.addLine(to: p) }
                }
                chemin.lineJoinStyle = .round
                chemin.lineCapStyle = .round
                if let lisere = trace.lisere {
                    lisere.setStroke()
                    chemin.lineWidth = trace.epaisseur * HZCiel.rapportDuLisere
                    chemin.stroke()
                }
                trace.couleur.setStroke()
                chemin.lineWidth = trace.epaisseur
                chemin.stroke()
            }
        }
        ecrireLeCache(cle, image)
        return image
    }

    // MARK: - Situer une ville

    private static let cleDesVilles = "haizo.vuesDuCiel.villes"

    /// Les coordonnées d'une adresse, gardées sur l'appareil une fois trouvées : une ville ne
    /// bouge pas, et Apple n'a pas à la recevoir deux fois.
    private static func situer(_ adresse: String) async -> CLLocationCoordinate2D? {
        var connues = UserDefaults.standard.dictionary(forKey: cleDesVilles) as? [String: [Double]] ?? [:]
        if let c = connues[adresse], c.count == 2 {
            return CLLocationCoordinate2D(latitude: c[0], longitude: c[1])
        }
        guard let lieu = try? await CLGeocoder().geocodeAddressString(adresse).first?.location?.coordinate
        else { return nil }
        connues[adresse] = [lieu.latitude, lieu.longitude]
        UserDefaults.standard.set(connues, forKey: cleDesVilles)
        return lieu
    }

    // MARK: - Le cache

    private static var dossier: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("VuesDuCiel", isDirectory: true)
    }

    private static func fichier(_ cle: String) -> URL? {
        dossier?.appendingPathComponent(empreinte(cle)).appendingPathExtension("png")
    }

    private static func lireLeCache(_ cle: String) -> UIImage? {
        guard let url = fichier(cle), let donnees = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: donnees, scale: HZCiel.echelle)
    }

    private static func ecrireLeCache(_ cle: String, _ image: UIImage) {
        guard let dossier, let url = fichier(cle), let donnees = image.pngData() else { return }
        try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        try? donnees.write(to: url, options: .atomic)
    }

    /// FNV-1a sur 64 bits : un nom de fichier stable d'un lancement à l'autre (`hashValue` ne l'est
    /// pas), sans caractère interdit.
    static func empreinte(_ texte: String) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for octet in texte.utf8 {
            h ^= UInt64(octet)
            h = h &* 0x0000_0100_0000_01b3
        }
        return String(h, radix: 16)
    }
}
