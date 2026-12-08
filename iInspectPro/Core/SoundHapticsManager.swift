import Foundation
import AVFoundation
import AudioToolbox
import UIKit

@MainActor
final class SoundHapticsManager: ObservableObject {
    static let shared = SoundHapticsManager()

    private static let muteKey = "iInspectPro.isMuted"

    @Published var isMuted: Bool {
        didSet {
            UserDefaults.standard.set(isMuted, forKey: Self.muteKey)
        }
    }

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let notificationFeedback = UINotificationFeedbackGenerator()

    private init() {
        self.isMuted = UserDefaults.standard.bool(forKey: Self.muteKey)
        configureAudioSession()
        lightImpact.prepare()
        mediumImpact.prepare()
        notificationFeedback.prepare()
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Safe fallback: audio session configuration may fail in restricted states; haptics still work.
        }
    }

    func toggleMute() {
        isMuted.toggle()
        lightImpact.impactOccurred()
        if !isMuted {
            AudioServicesPlaySystemSound(1104)
        }
    }

    func playTap() {
        lightImpact.impactOccurred(intensity: 0.7)
        guard !isMuted else { return }
        AudioServicesPlaySystemSound(1104)
    }

    func playSuccess() {
        notificationFeedback.notificationOccurred(.success)
        guard !isMuted else { return }
        AudioServicesPlaySystemSound(1057)
    }

    func playFail() {
        notificationFeedback.notificationOccurred(.error)
        guard !isMuted else { return }
        AudioServicesPlaySystemSound(1053)
    }

    func playWarning() {
        notificationFeedback.notificationOccurred(.warning)
        guard !isMuted else { return }
        AudioServicesPlaySystemSound(1073)
    }

    func playTick() {
        mediumImpact.impactOccurred(intensity: 0.45)
        guard !isMuted else { return }
        AudioServicesPlaySystemSound(1103)
    }
}
