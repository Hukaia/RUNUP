import Foundation

/// Builds a standard GPX 1.1 track file from a real GPS run — the one honest way to let her take
/// her own data elsewhere (Strava, Garmin Connect, a spreadsheet) instead of it being locked into
/// Haizo forever.
///
/// # CE QU'IL CONTIENT, ET SEULEMENT ÇA
///
/// La position de chaque point, et depuis le 20 décembre 2026 son altitude (quand le GPS la jugeait
/// fiable) et son heure réelle (`RoutePoint.time`). Un tracé enregistré avant n'a pas d'heures :
/// le fichier n'en porte pas, plutôt que des heures fabriquées. C'est la même règle que pour Strava
/// (`StravaPartage`) : un fichier sans heures n'y part pas comme une activité GPS.
///
/// A manually-logged or no-GPS run has an empty `route` and has nothing real to export — callers
/// should check `run.route.isEmpty` before offering this.
enum GPXExporter {
    static func build(run: RunRecord) -> String {
        let horodatage = ISO8601DateFormatter()
        let points = run.route.map { point -> String in
            var interieur = ""
            // Le point décimal, dans toutes les langues : c'est un fichier, pas un texte affiché.
            if let altitude = point.altitude {
                interieur += "<ele>\(String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), altitude))</ele>"
            }
            if let heure = point.time { interieur += "<time>\(horodatage.string(from: heure))</time>" }
            return "      <trkpt lat=\"\(point.lat)\" lon=\"\(point.lng)\">\(interieur)</trkpt>"
        }.joined(separator: "\n")
        let name = xmlEscape(run.title)
        let isoDate = horodatage.string(from: run.date)
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Haizo" xmlns="http://www.topografix.com/GPX/1/1">
          <metadata>
            <name>\(name)</name>
            <time>\(isoDate)</time>
          </metadata>
          <trk>
            <name>\(name)</name>
            <trkseg>
        \(points)
            </trkseg>
          </trk>
        </gpx>
        """
    }

    /// Chaque point a-t-il son heure ? C'est la condition pour envoyer le tracé à Strava comme une
    /// activité GPS : un seul point sans heure, et Strava calculerait des temps faux.
    static func porteSesHeures(_ run: RunRecord) -> Bool {
        !run.route.isEmpty && run.route.allSatisfy { $0.time != nil }
    }

    /// Writes to a temp file and returns its URL, or nil if there's nothing real to write —
    /// callers hand this straight to `ShareLink(item:)`.
    static func fileURL(for run: RunRecord) -> URL? {
        guard !run.route.isEmpty else { return nil }
        // Deterministic filename per run, so a temp file already on disk from a previous export
        // (opening the same row's context menu twice, or re-exporting after backgrounding) is
        // reused instead of rebuilding the XML string and rewriting it — this closure runs
        // synchronously on the main thread right as the context menu opens, and for a long run
        // (thousands of `<trkpt>` lines) that's a real, if brief, stall the naive every-time
        // rewrite doesn't need to pay more than once.
        let filename = "Haizo-\(Int(run.date.timeIntervalSince1970))-\(run.route.count).gpx"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        if FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        do {
            try build(run: run).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    private static func xmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}
