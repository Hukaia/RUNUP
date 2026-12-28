import Foundation

/// LA FRÉQUENCE CARDIAQUE MOYENNE D'UNE COURSE SUIVIE AU TÉLÉPHONE (28 décembre 2026).
///
/// `LiveRunViewModel.stop()` enregistrait `heartRate ?? 0` comme « moyenne » : c'est-à-dire le
/// DERNIER chiffre reçu, celui du sprint final ou de l'arrêt sur le trottoir. Une sortie de
/// 50 minutes à 145 terminée par une accélération à 178 était enregistrée à 178, et l'historique,
/// le club et Strava recevaient ce chiffre.
///
/// La moyenne se fait désormais sur le temps COURU : un échantillon par seconde de course, la
/// valeur affichée à ce moment-là. Les pauses ne comptent pas (le minuteur ne tourne pas), ni les
/// secondes sans fréquence (montre retirée, chiffre périmé) : elles n'ont rien mesuré.
struct MoyenneCardiaque: Equatable {
    private(set) var somme: Double = 0
    private(set) var secondes: Int = 0

    mutating func compter(_ bpm: Int?) {
        guard let bpm, bpm > 0 else { return }
        somme += Double(bpm)
        secondes += 1
    }

    /// 0 sans aucune mesure : c'est la valeur que l'historique sait déjà taire.
    var moyenne: Int {
        secondes > 0 ? Int((somme / Double(secondes)).rounded()) : 0
    }
}
