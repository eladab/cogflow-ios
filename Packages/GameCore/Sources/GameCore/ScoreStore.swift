import Foundation

public enum ScoreStore {
    public static let defaultsKey = "orbit.bestScore"

    public static func load(defaults: UserDefaults = .standard, key: String = defaultsKey) -> Int {
        guard defaults.object(forKey: key) != nil else { return 0 }
        return max(0, defaults.integer(forKey: key))
    }

    public static func save(_ score: Int, defaults: UserDefaults = .standard, key: String = defaultsKey) {
        defaults.set(max(0, score), forKey: key)
    }
}
