import XCTest
@testable import GameCore

final class WinEvaluatorTests: XCTestCase {
    func testFlowShareNeedsWindowThroughputAndHold() {
        var evaluator = WinEvaluator(
            config: WinConfig(
                targets: [
                    BinTarget(binID: 1, title: "A", metric: .flowShare(min: 0.45, max: 0.55)),
                    BinTarget(binID: 2, title: "B", metric: .flowShare(min: 0.45, max: 0.55))
                ],
                windowSize: 10,
                minimumWindow: 8,
                minimumThroughput: 1.0,
                holdDuration: 4.0
            )
        )

        for index in 0..<10 {
            evaluator.record(Delivery(time: Double(index) * 0.3, binID: index.isMultiple(of: 2) ? 1 : 2, color: .silver))
        }
        var snapshot = evaluator.evaluate()
        XCTAssertEqual(snapshot.gauges[0].value, 0.5, accuracy: 0.001)
        XCTAssertTrue(snapshot.gauges[0].inBand)
        XCTAssertTrue(snapshot.gauges[1].inBand)

        // Advance time so throughput uses the recorded deliveries.
        for _ in 0..<20 {
            snapshot = evaluator.tick(deltaTime: 0.15)
        }
        XCTAssertGreaterThan(snapshot.throughput, 0)

        // Hold still needs continuous green time.
        XCTAssertFalse(snapshot.won)
        for _ in 0..<40 {
            snapshot = evaluator.tick(deltaTime: 0.1)
        }
        XCTAssertTrue(snapshot.allTargetsMet || snapshot.won)
    }

    func testLeavingTheBandResetsHold() {
        var evaluator = WinEvaluator(
            config: WinConfig(
                targets: [BinTarget(binID: 7, title: "Pour", metric: .flowShare(min: 0.8, max: 1))],
                windowSize: 10,
                minimumWindow: 6,
                minimumThroughput: 0.5,
                holdDuration: 4
            )
        )
        for index in 0..<8 {
            evaluator.record(Delivery(time: Double(index) * 0.2, binID: 7, color: .silver))
        }
        for _ in 0..<20 {
            _ = evaluator.tick(deltaTime: 0.1)
        }
        XCTAssertGreaterThan(evaluator.holdElapsed, 0)

        for index in 0..<8 {
            evaluator.record(Delivery(time: 3 + Double(index) * 0.2, binID: 99, color: .silver))
        }
        let snapshot = evaluator.tick(deltaTime: 0.1)
        XCTAssertEqual(evaluator.holdElapsed, 0, accuracy: 0.0001)
        XCTAssertFalse(snapshot.won)
        XCTAssertFalse(snapshot.gauges[0].inBand)
    }

    func testColorAccuracyUsesBinContents() {
        var evaluator = WinEvaluator(
            config: WinConfig(
                targets: [
                    BinTarget(binID: 1, title: "Red", metric: .colorAccuracy(.red, min: 0.9)),
                    BinTarget(binID: 2, title: "Blue", metric: .colorAccuracy(.blue, min: 0.9))
                ],
                windowSize: 20,
                minimumWindow: 10,
                minimumThroughput: 0.5,
                holdDuration: 4
            )
        )
        for index in 0..<10 {
            evaluator.record(Delivery(time: Double(index) * 0.25, binID: 1, color: .red))
            evaluator.record(Delivery(time: Double(index) * 0.25 + 0.1, binID: 2, color: .blue))
        }
        let snapshot = evaluator.evaluate()
        XCTAssertEqual(snapshot.gauges[0].value, 1, accuracy: 0.001)
        XCTAssertEqual(snapshot.gauges[1].value, 1, accuracy: 0.001)
        XCTAssertTrue(snapshot.gauges[0].inBand)
        XCTAssertTrue(snapshot.gauges[1].inBand)
    }

    func testZeroFlowCannotWin() {
        var evaluator = WinEvaluator(
            config: WinConfig(
                targets: [BinTarget(binID: 1, title: "A", metric: .flowShare(min: 0, max: 1))],
                minimumThroughput: 1.0,
                holdDuration: 1
            )
        )
        for _ in 0..<30 {
            _ = evaluator.tick(deltaTime: 0.1)
        }
        XCTAssertFalse(evaluator.won)
        XCTAssertFalse(evaluator.evaluate().throughputOK)
    }

    func testHoldCompletesAfterFourSecondsInBand() {
        var evaluator = WinEvaluator(
            config: WinConfig(
                targets: [BinTarget(binID: 1, title: "A", metric: .flowShare(min: 0.9, max: 1))],
                windowSize: 12,
                minimumWindow: 8,
                minimumThroughput: 1.5,
                holdDuration: 4
            )
        )
        var time = 0.0
        for _ in 0..<80 {
            time += 0.25
            evaluator.record(Delivery(time: time, binID: 1, color: .silver))
            _ = evaluator.tick(deltaTime: 0.25)
        }
        XCTAssertTrue(evaluator.won)
        XCTAssertEqual(evaluator.evaluate().holdProgress, 1, accuracy: 0.001)
    }
}
