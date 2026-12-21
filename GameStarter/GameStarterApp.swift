import SwiftUI
import UIKit

@main
struct GameStarterApp: App {
    @State private var model: GameModel

    init() {
        if ProcessInfo.processInfo.arguments.contains("-UITesting") {
            UIView.setAnimationsEnabled(false)
        }
        let ink = UIColor(red: 0.043, green: 0.063, blue: 0.125, alpha: 1)
        UIWindow.appearance().backgroundColor = ink
        _model = State(initialValue: GameModel(defaults: AppDefaults.current))
    }

    var body: some Scene {
        WindowGroup {
            GameScreen(model: model)
        }
    }
}

enum AppDefaults {
    static let uiTestSuite = "orbit.uitests"

    static var current: UserDefaults {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-UITesting") else { return .standard }
        let defaults = UserDefaults(suiteName: uiTestSuite) ?? .standard
        defaults.removePersistentDomain(forName: uiTestSuite)
        return defaults
    }
}
