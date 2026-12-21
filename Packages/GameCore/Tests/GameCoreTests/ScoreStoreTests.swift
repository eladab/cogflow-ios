import XCTest
@testable import GameCore

final class ScoreStoreTests: XCTestCase {
    func testBestScoreRoundTripsAndRejectsJunk() throws {
        let suite = "ScoreStoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertEqual(ScoreStore.load(defaults: defaults), 0)

        ScoreStore.save(42, defaults: defaults)
        XCTAssertEqual(ScoreStore.load(defaults: defaults), 42)

        ScoreStore.save(-8, defaults: defaults)
        XCTAssertEqual(ScoreStore.load(defaults: defaults), 0)

        defaults.set("nope", forKey: ScoreStore.defaultsKey)
        XCTAssertEqual(ScoreStore.load(defaults: defaults), 0)
    }
}
