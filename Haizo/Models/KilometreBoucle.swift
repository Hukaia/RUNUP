import Foundation

/// Le kilomètre qui vient de se boucler pendant une course en direct, pour son bandeau
/// (deuxième passe, 14 décembre 2026). Voir `HZBandeauDuKilometre` et `LiveRunView`.
struct KilometreBoucle: Equatable {
    let numero: Int
    let temps: String
    let plusRapide: Bool

    /// Le dernier kilomètre des temps donnés, et s'il est le plus rapide de la sortie (à partir
    /// du deuxième : le premier est forcément le plus rapide de lui-même ; égaler n'est pas battre).
    static func dernier(_ secondes: [Double]) -> KilometreBoucle? {
        guard let dernier = secondes.last, dernier > 0 else { return nil }
        let avant = secondes.dropLast().filter { $0 > 0 }
        return KilometreBoucle(numero: secondes.count, temps: PaceModel.formatDuration(dernier),
                               plusRapide: !avant.isEmpty && dernier < (avant.min() ?? 0))
    }
}
