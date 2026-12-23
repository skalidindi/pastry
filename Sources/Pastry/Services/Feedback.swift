import AppKit
import SwiftUI

/// Animation that follows Settings → Appearance → Animations and macOS's Reduce Motion.
@MainActor
enum Motion {
    static var isOn: Bool {
        Preferences.shared.animations && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// For a card that grows or shrinks.
    static var spring: Animation? { isOn ? .spring(response: 0.3, dampingFraction: 0.78) : nil }

    static func ease(_ seconds: Double) -> Animation? { isOn ? .easeOut(duration: seconds) : nil }

    /// A window animation length, or zero to jump straight there.
    static func duration(_ seconds: Double) -> Double { isOn ? seconds : 0 }
}

/// Short, quiet system sounds, only when Settings → General → Sound effects is on.
@MainActor
enum Sounds {
    enum Cue {
        case copy, paste

        var name: String {
            switch self {
            case .copy: "Tink"
            case .paste: "Pop"
            }
        }
    }

    static func play(_ cue: Cue) {
        guard Preferences.shared.soundEffects,
            let sound = NSSound(named: cue.name)?.copy() as? NSSound
        else { return }
        sound.volume = 0.3
        sound.play()
    }
}
