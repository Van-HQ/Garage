import Foundation

/// The parts of a vehicle that can be edited on the phone. Mileage is deliberately missing:
/// the database works it out from mileage logs.
public struct VehicleDetails: Equatable, Sendable {
    public var name: String
    public var make: String
    public var model: String
    public var year: Int
    public var avgDailyMiles: Double

    /// Builds the details from what was typed. Nil if something can't be saved:
    /// an empty nickname, a year that isn't a real one, or miles per day that isn't zero or more.
    public init?(name: String, make: String, model: String, year: String, avgDailyMiles: String) {
        func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
        let name = trimmed(name)
        guard !name.isEmpty,
              let year = Int(trimmed(year)), (1900...2100).contains(year),
              let miles = Double(trimmed(avgDailyMiles).replacingOccurrences(of: ",", with: ".")),
              miles.isFinite, miles >= 0
        else { return nil }
        self.name = name
        self.make = trimmed(make)
        self.model = trimmed(model)
        self.year = year
        self.avgDailyMiles = miles
    }

    /// "25" rather than "25.0", while keeping a value like 25.5 as it is.
    public static func milesText(_ miles: Double) -> String {
        miles == miles.rounded() && abs(miles) < 1e9 ? String(Int(miles)) : String(miles)
    }
}
