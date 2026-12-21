import UIKit

/// Optional taps. The About sheet writes `storageKey` in `UserDefaults.standard`.
/// The simulator and a disabled toggle both stay quiet.
enum Haptics {
    static let storageKey = "orbit.hapticsEnabled"

    static var isEnabled: Bool {
        get {
            guard UserDefaults.standard.object(forKey: storageKey) != nil else { return true }
            return UserDefaults.standard.bool(forKey: storageKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: storageKey)
        }
    }

    static func flip() {
        guard isEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func collect() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
    }

    static func crash() {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
