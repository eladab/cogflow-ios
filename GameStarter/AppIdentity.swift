import Foundation

enum AppIdentity {
    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "Unknown"
    }

    static var marketingVersion: String {
        string(for: "CFBundleShortVersionString") ?? "0.1.0"
    }

    static var buildNumber: String {
        string(for: "CFBundleVersion") ?? "1"
    }

    private static func string(for key: String) -> String? {
        Bundle.main.object(forInfoDictionaryKey: key) as? String
    }
}
