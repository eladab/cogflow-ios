import Foundation

/// Radians helpers shared by the simulation and the scene.
public enum Angle {
    public static let tau = Double.pi * 2

    /// Folds any finite angle into `[0, 2π)`. Non-finite input becomes `0`.
    public static func wrap(_ radians: Double) -> Double {
        guard radians.isFinite else { return 0 }
        let remainder = radians.truncatingRemainder(dividingBy: tau)
        return remainder < 0 ? remainder + tau : remainder
    }

    /// Signed shortest turn from `start` to `end`, in `(-π, π]`.
    public static func shortestDelta(from start: Double, to end: Double) -> Double {
        var delta = wrap(end) - wrap(start)
        if delta > .pi { delta -= tau }
        if delta <= -.pi { delta += tau }
        return delta
    }

    /// Smallest unsigned separation between two angles, in `[0, π]`.
    public static func separation(_ a: Double, _ b: Double) -> Double {
        abs(shortestDelta(from: a, to: b))
    }
}
