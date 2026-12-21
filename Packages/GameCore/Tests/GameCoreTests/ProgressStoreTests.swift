import XCTest
@testable import GameCore

final class ProgressStoreTests: XCTestCase {
    func testProgressRoundTripsAndKeepsBestStars() throws {
        let suite = "ProgressStoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertTrue(ProgressStore.load(defaults: defaults).isEmpty)
        ProgressStore.markComplete(levelID: 1, stars: 2, defaults: defaults)
        ProgressStore.markComplete(levelID: 1, stars: 1, defaults: defaults)
        let loaded = ProgressStore.load(defaults: defaults)
        XCTAssertEqual(loaded[1]?.completed, true)
        XCTAssertEqual(loaded[1]?.stars, 2)
    }
}
