import SwiftUI
import UIKit

@main
struct CogflowApp: App {
    @State private var model: GameModel

    init() {
        if ProcessInfo.processInfo.arguments.contains("-UITesting") {
            UIView.setAnimationsEnabled(false)
        }
        let slate = UIColor(red: 0.10, green: 0.11, blue: 0.13, alpha: 1)
        UIWindow.appearance().backgroundColor = slate
        _model = State(initialValue: GameModel(defaults: AppDefaults.current))
    }

    var body: some Scene {
        WindowGroup {
            GameScreen(model: model)
        }
    }
}

enum AppDefaults {
    static let uiTestSuite = "cogflow.uitests"

    static var current: UserDefaults {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-UITesting") else { return .standard }
        let defaults = UserDefaults(suiteName: uiTestSuite) ?? .standard
        defaults.removePersistentDomain(forName: uiTestSuite)
        return defaults
    }
}
