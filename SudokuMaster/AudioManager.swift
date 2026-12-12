import AVFoundation
import UIKit

/// Sounds (übernommene Android-Assets als M4A) und Haptik.
final class AudioManager {
    static let shared = AudioManager()
    private var players: [String: AVAudioPlayer] = [:]
    private var musicPlayer: AVAudioPlayer?
    var soundEnabled = true
    var musicEnabled = false

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
    }

    func play(_ name: String) {
        guard soundEnabled else { return }
        if players[name] == nil {
            guard let url = Bundle.main.url(forResource: name, withExtension: "m4a", subdirectory: "Audio")
                    ?? Bundle.main.url(forResource: name, withExtension: "m4a") else { return }
            players[name] = try? AVAudioPlayer(contentsOf: url)
            players[name]?.prepareToPlay()
        }
        players[name]?.currentTime = 0
        players[name]?.play()
    }

    func startMusic() {
        guard musicEnabled, musicPlayer == nil,
              let url = Bundle.main.url(forResource: "musik_ozean", withExtension: "m4a", subdirectory: "Audio")
                ?? Bundle.main.url(forResource: "musik_ozean", withExtension: "m4a") else { return }
        musicPlayer = try? AVAudioPlayer(contentsOf: url)
        musicPlayer?.numberOfLoops = -1
        musicPlayer?.volume = 0.35
        musicPlayer?.play()
    }

    func stopMusic() { musicPlayer?.stop(); musicPlayer = nil }

    func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
    func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}
