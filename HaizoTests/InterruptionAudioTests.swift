import XCTest
import AVFoundation
@testable import Haizo

/// UN APPEL EN PLEINE ANNONCE NE TAIT PLUS LA VOIX POUR LE RESTE DE LA COURSE. Ce qui se vérifie
/// sans appareil : la lecture de la notification d'interruption d'iOS.
final class InterruptionAudioTests: XCTestCase {

    func testLeDebutDUneInterruptionEstReconnu() {
        let infos: [AnyHashable: Any] = [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue]
        XCTAssertTrue(VoiceCoachController.interruptionCommence(infos))
    }

    func testLaFinNeDeclencheRien() {
        let infos: [AnyHashable: Any] = [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.ended.rawValue]
        XCTAssertFalse(VoiceCoachController.interruptionCommence(infos),
                       "on ne reprend pas une phrase coupée : l'allure a changé pendant l'appel")
    }

    func testUneNotificationIncompleteNeDeclencheRien() {
        XCTAssertFalse(VoiceCoachController.interruptionCommence(nil))
        XCTAssertFalse(VoiceCoachController.interruptionCommence([AVAudioSessionInterruptionTypeKey: "began"]))
    }
}
