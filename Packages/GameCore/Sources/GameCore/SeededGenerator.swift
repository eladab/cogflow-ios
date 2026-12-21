import Foundation

/// SplitMix64. The same seed always yields the same stream, so a run can be replayed in tests.
public struct SeededGenerator: RandomNumberGenerator, Equatable, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    /// A value in `[0, 1)`.
    public mutating func nextUnitInterval() -> Double {
        Double(next() >> 11) / 9_007_199_254_740_992
    }
}
