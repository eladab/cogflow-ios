import Foundation

public struct LevelProgress: Equatable, Sendable, Codable {
    public var completed: Bool
    public var stars: Int

    public init(completed: Bool = false, stars: Int = 0) {
        self.completed = completed
        self.stars = max(0, min(3, stars))
    }
}

public enum ProgressStore {
    public static let defaultsKey = "cogflow.progress"

    public static func load(defaults: UserDefaults = .standard, key: String = defaultsKey) -> [Int: LevelProgress] {
        guard let data = defaults.data(forKey: key) else { return [:] }
        guard let decoded = try? JSONDecoder().decode([String: LevelProgress].self, from: data) else { return [:] }
        var result: [Int: LevelProgress] = [:]
        for (raw, value) in decoded {
            if let id = Int(raw) {
                result[id] = LevelProgress(completed: value.completed, stars: value.stars)
            }
        }
        return result
    }

    public static func save(_ progress: [Int: LevelProgress], defaults: UserDefaults = .standard, key: String = defaultsKey) {
        var encoded: [String: LevelProgress] = [:]
        for (id, value) in progress {
            encoded[String(id)] = LevelProgress(completed: value.completed, stars: value.stars)
        }
        if let data = try? JSONEncoder().encode(encoded) {
            defaults.set(data, forKey: key)
        }
    }

    public static func markComplete(levelID: Int, stars: Int = 3, defaults: UserDefaults = .standard, key: String = defaultsKey) {
        var progress = load(defaults: defaults, key: key)
        let previous = progress[levelID] ?? LevelProgress()
        progress[levelID] = LevelProgress(completed: true, stars: max(previous.stars, stars))
        save(progress, defaults: defaults, key: key)
    }
}
