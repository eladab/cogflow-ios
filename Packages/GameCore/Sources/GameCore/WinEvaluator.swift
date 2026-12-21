import Foundation

public enum BinMetric: Equatable, Sendable {
    /// Share of delivered marbles that landed in this bin, as a closed band.
    case flowShare(min: Double, max: Double)
    /// Fraction of marbles in this bin that match `color`.
    case colorAccuracy(MarbleColor, min: Double)
}

public struct BinTarget: Equatable, Sendable {
    public var binID: Int
    public var title: String
    public var metric: BinMetric

    public init(binID: Int, title: String, metric: BinMetric) {
        self.binID = binID
        self.title = title
        self.metric = metric
    }
}

public struct WinConfig: Equatable, Sendable {
    public var targets: [BinTarget]
    public var windowSize: Int
    public var minimumWindow: Int
    public var minimumThroughput: Double
    public var holdDuration: Double

    public init(
        targets: [BinTarget],
        windowSize: Int = 24,
        minimumWindow: Int = 10,
        minimumThroughput: Double = 1.0,
        holdDuration: Double = 4.0
    ) {
        self.targets = targets
        self.windowSize = max(4, windowSize)
        self.minimumWindow = max(4, minimumWindow)
        self.minimumThroughput = max(0, minimumThroughput)
        self.holdDuration = max(0.5, holdDuration)
    }
}

public struct Delivery: Equatable, Sendable {
    public var time: Double
    public var binID: Int
    public var color: MarbleColor

    public init(time: Double, binID: Int, color: MarbleColor) {
        self.time = time
        self.binID = binID
        self.color = color
    }
}

public struct BinGauge: Equatable, Sendable {
    public var binID: Int
    public var title: String
    public var value: Double
    public var targetMin: Double
    public var targetMax: Double
    public var inBand: Bool
    public var sampleCount: Int

    public init(
        binID: Int,
        title: String,
        value: Double,
        targetMin: Double,
        targetMax: Double,
        inBand: Bool,
        sampleCount: Int
    ) {
        self.binID = binID
        self.title = title
        self.value = value
        self.targetMin = targetMin
        self.targetMax = targetMax
        self.inBand = inBand
        self.sampleCount = sampleCount
    }
}

public struct WinSnapshot: Equatable, Sendable {
    public var gauges: [BinGauge]
    public var throughput: Double
    public var throughputOK: Bool
    public var allTargetsMet: Bool
    public var holdProgress: Double
    public var holdElapsed: Double
    public var won: Bool
    public var delivered: Int
    public var lost: Int

    public init(
        gauges: [BinGauge] = [],
        throughput: Double = 0,
        throughputOK: Bool = false,
        allTargetsMet: Bool = false,
        holdProgress: Double = 0,
        holdElapsed: Double = 0,
        won: Bool = false,
        delivered: Int = 0,
        lost: Int = 0
    ) {
        self.gauges = gauges
        self.throughput = throughput
        self.throughputOK = throughputOK
        self.allTargetsMet = allTargetsMet
        self.holdProgress = holdProgress
        self.holdElapsed = holdElapsed
        self.won = won
        self.delivered = delivered
        self.lost = lost
    }

    public static let empty = WinSnapshot()
}

public struct WinEvaluator: Equatable, Sendable {
    public let config: WinConfig
    public private(set) var deliveries: [Delivery]
    public private(set) var lost: Int
    public private(set) var holdElapsed: Double
    public private(set) var won: Bool
    public private(set) var elapsed: Double

    public init(config: WinConfig) {
        self.config = config
        self.deliveries = []
        self.lost = 0
        self.holdElapsed = 0
        self.won = false
        self.elapsed = 0
    }

    public mutating func reset() {
        deliveries = []
        lost = 0
        holdElapsed = 0
        won = false
        elapsed = 0
    }

    public mutating func record(_ delivery: Delivery) {
        deliveries.append(delivery)
        if deliveries.count > config.windowSize * 4 {
            deliveries.removeFirst(deliveries.count - config.windowSize * 3)
        }
    }

    public mutating func recordLost() {
        lost += 1
    }

    public mutating func tick(deltaTime: Double) -> WinSnapshot {
        let dt = deltaTime.isFinite && deltaTime > 0 ? deltaTime : 0
        elapsed += dt
        let snapshot = evaluate()
        if won {
            return snapshot
        }
        if snapshot.allTargetsMet && snapshot.throughputOK {
            holdElapsed += dt
        } else {
            holdElapsed = 0
        }
        if holdElapsed + 1e-9 >= config.holdDuration {
            won = true
            holdElapsed = config.holdDuration
        }
        return evaluate()
    }

    public func evaluate() -> WinSnapshot {
        let window = Array(deliveries.suffix(config.windowSize))
        let throughput = currentThroughput()
        let throughputOK = throughput + 1e-9 >= config.minimumThroughput && window.count >= config.minimumWindow
        var gauges: [BinGauge] = []
        var allMet = !config.targets.isEmpty && window.count >= config.minimumWindow

        for target in config.targets {
            let gauge = gauge(for: target, window: window)
            gauges.append(gauge)
            if !gauge.inBand {
                allMet = false
            }
        }

        let progress = min(1, holdElapsed / config.holdDuration)
        return WinSnapshot(
            gauges: gauges,
            throughput: throughput,
            throughputOK: throughputOK,
            allTargetsMet: allMet && throughputOK,
            holdProgress: won ? 1 : progress,
            holdElapsed: holdElapsed,
            won: won,
            delivered: deliveries.count,
            lost: lost
        )
    }

    private func gauge(for target: BinTarget, window: [Delivery]) -> BinGauge {
        switch target.metric {
        case let .flowShare(minShare, maxShare):
            let count = window.filter { $0.binID == target.binID }.count
            let value = window.isEmpty ? 0 : Double(count) / Double(window.count)
            let ready = window.count >= config.minimumWindow
            let inBand = ready && value + 1e-9 >= minShare && value - 1e-9 <= maxShare
            return BinGauge(
                binID: target.binID,
                title: target.title,
                value: value,
                targetMin: minShare,
                targetMax: maxShare,
                inBand: inBand,
                sampleCount: window.count
            )
        case let .colorAccuracy(color, minAccuracy):
            let inBin = window.filter { $0.binID == target.binID }
            let matches = inBin.filter { $0.color == color }.count
            let value = inBin.isEmpty ? 0 : Double(matches) / Double(inBin.count)
            let ready = inBin.count >= max(4, config.minimumWindow / 2)
            let inBand = ready && value + 1e-9 >= minAccuracy
            return BinGauge(
                binID: target.binID,
                title: target.title,
                value: value,
                targetMin: minAccuracy,
                targetMax: 1,
                inBand: inBand,
                sampleCount: inBin.count
            )
        }
    }

    private func currentThroughput() -> Double {
        let horizon = 3.0
        let recent = deliveries.filter { elapsed - $0.time <= horizon }
        guard elapsed > 0.25 else { return 0 }
        let span = min(horizon, elapsed)
        return Double(recent.count) / span
    }
}
