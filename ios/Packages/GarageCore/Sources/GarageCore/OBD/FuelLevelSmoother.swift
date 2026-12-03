import Foundation

/// The fuel level the car reports swings with fuel sloshing in the tank, so the gauge shows
/// the average of the last couple of minutes instead of each raw reading.
public struct FuelLevelSmoother: Sendable {
    public var window: TimeInterval
    private var points: [(value: Double, at: Date)] = []

    public init(window: TimeInterval = 120) { self.window = window }

    /// Adds a raw reading and returns the smoothed level.
    public mutating func add(_ value: Double, at time: Date) -> Double {
        points.append((value, time))
        points.removeAll { time.timeIntervalSince($0.at) > window }
        return points.map(\.value).reduce(0, +) / Double(points.count)
    }

    public mutating func reset() { points = [] }
}
