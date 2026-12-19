import Foundation

/// La course en direct, côté coureur (chantiers Ladder, 19 décembre 2026).
///
/// Quand « Montrer quand je cours » est allumé, la sortie s'annonce au départ, signale toutes les
/// minutes qu'elle continue (avec sa distance, rien d'autre), et chaque signal rapporte les
/// encouragements reçus depuis le précédent. La voix les dit (« Léa t'encourage »), l'écran les
/// affiche, et à l'arrivée la liste complète part sur le relevé.
///
/// # Ce qui n'en sort pas
///
/// Ni position, ni tracé, ni allure. Le serveur garde la ligne le temps de la sortie et l'efface
/// à l'arrivée (voir `lib/enDirect.js`).
///
/// # Une panne de réseau ne coûte rien à la course
///
/// Tout est `try?` : un départ refusé, un signal perdu, une arrivée qui n'aboutit pas ne touchent
/// ni au chrono, ni au GPS, ni au relevé. Le pire est qu'un encouragement ne soit pas dit en
/// courant ; il reste alors sur le serveur jusqu'à la sortie suivante, qui l'efface.
@MainActor
final class CourseEnDirect {
    /// Une minute : ce que le serveur attend entre deux encouragements de la même personne, et
    /// le temps qu'il laisse avant de déclarer la sortie éteinte (trois signaux manqués).
    static let intervalleDuSignal: Duration = .seconds(60)

    private let service: ClubService
    private let discipline: Discipline
    private var depart: Task<Void, Never>?
    private var boucle: Task<Void, Never>?
    private var deja: Set<String> = []
    private(set) var noms: [String] = []

    init(service: ClubService, discipline: Discipline) {
        self.service = service
        self.discipline = discipline
    }

    /// Faut-il annoncer cette sortie ? Le réglage, un compte, et une discipline où la voix porte :
    /// en natation, personne n'entend rien et le téléphone reste au bord du bassin.
    static func doitSAnnoncer(montrer: Bool, connecte: Bool, discipline: Discipline, demonstration: Bool) -> Bool {
        montrer && connecte && discipline != .swim && !demonstration
    }

    /// La phrase dite à la coureuse, traduite.
    static func phrase(pour nom: String) -> String {
        String(localized: "\(nom) t'encourage !")
    }

    /// Les noms à garder, dans l'ordre du premier encouragement et sans doublon. Ce que le serveur
    /// rend à l'arrivée fait foi ; ce que les signaux ont déjà apporté sert de repli si
    /// l'arrivée n'a pas abouti.
    static func fusion(recus: [String], fin: [String]?) -> [String] {
        guard let fin, !fin.isEmpty else { return recus }
        var vus = Set<String>()
        return fin.filter { vus.insert($0).inserted }
    }

    /// Les gens du club de démonstration qui courent « en ce moment », pour les captures : Inès
    /// partie il y a 34 minutes, Camille il y a 12. Jamais appelé hors démonstration.
    static var demonstration: [CoureurEnDirect] {
        let maintenant = Demonstration.maintenant
        return [
            CoureurEnDirect(userId: "2", nom: "Inès", avatarUrl: nil,
                            depuis: maintenant.addingTimeInterval(-34 * 60), distanceKm: 6.2,
                            discipline: Discipline.run.rawValue, vientDEncourager: false),
            CoureurEnDirect(userId: "6", nom: "Camille", avatarUrl: nil,
                            depuis: maintenant.addingTimeInterval(-12 * 60), distanceKm: 2.4,
                            discipline: Discipline.trail.rawValue, vientDEncourager: true),
        ]
    }

    /// Lance l'annonce et la boucle du signal. `distance` est relue à chaque minute ;
    /// `quandOnEncourage` reçoit chaque nouveau nom, une fois.
    func commencer(distance: @escaping @MainActor () -> Double,
                   quandOnEncourage: @escaping @MainActor (String) -> Void) {
        boucle?.cancel()
        let service = self.service
        let discipline = self.discipline.rawValue
        // Le départ à part de la boucle, pour que l'arrivée puisse l'attendre : une sortie arrêtée
        // dans les premières secondes enverrait sinon sa fin AVANT son départ, et resterait
        // « en cours » trois minutes chez les autres.
        let depart = Task { _ = try? await service.commencerLeDirect(discipline: discipline) }
        self.depart = depart
        boucle = Task { [weak self] in
            await depart.value
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.intervalleDuSignal)
                guard !Task.isCancelled, let self else { return }
                guard let signal = try? await service.signalerLeDirect(distanceKm: distance()) else { continue }
                // Le serveur n'a plus cette sortie (fin déjà reçue d'ailleurs, compte supprimé) :
                // inutile d'insister toutes les minutes.
                guard signal.enCours else { return }
                for recu in signal.encouragements where self.deja.insert(recu.id).inserted {
                    if !self.noms.contains(recu.nom) { self.noms.append(recu.nom) }
                    quandOnEncourage(recu.nom)
                }
            }
        }
    }

    /// L'arrivée (ou l'abandon) : arrête le signal, prévient le serveur, rend les noms.
    func terminer() async -> [String] {
        boucle?.cancel()
        boucle = nil
        await depart?.value
        depart = nil
        let fin = try? await service.terminerLeDirect()
        return Self.fusion(recus: noms, fin: fin?.map(\.nom))
    }
}
