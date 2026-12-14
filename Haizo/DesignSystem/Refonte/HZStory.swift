import SwiftUI

/// Les mesures de la story, en points de la story (360 × 640).
enum HZStory {
    static let hauteurDuPlan: CGFloat = 400
    static let tailleDuPlan = CGSize(width: 360, height: 400)
    static let marge: CGFloat = 22
    static let margeDeLaMarque: CGFloat = 8
    static let entreLesLignes: CGFloat = 4
    static let auDessusDesMesures: CGFloat = 10
    static let entreValeurEtLibelle: CGFloat = 2
    static let reductionDesMesures: CGFloat = 0.6
    static let traitDuTrace: CGFloat = 6
    static let traitDuLisere: CGFloat = 10
}
