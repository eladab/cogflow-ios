import UIKit

/// Optional taps. The About sheet writes `storageKey` in `UserDefaults.standard`.
enum Haptics {
    static let storageKey = "cogflow.hapticsEnabled"

    static var isEnabled: Bool {
        get {
            guard UserDefaults.standard.object(forKey: storageKey) != nil else { return true }
            return UserDefaults.standard.bool(forKey: storageKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: storageKey)
        }
    }

    static func snap() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.8)
    }

    static func rotate() {
        guard isEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func switchOn() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 0.9)
    }

    static func clear() {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
