import Foundation

/// A short recap of a finished drive, shown on CarPlay.
public struct TripSummary: Codable, Equatable, Sendable {
    public let tripID: UUID
    public let vehicleName: String
    public let endedAt: Date
    public let distanceMiles: Double
    public let duration: TimeInterval
    public let avgSpeedMph: Double?
    public let maxSpeedMph: Double?
    public let fuelUsedPercent: Double?
    /// Miles per gallon from the fuel the car reported burning. Optional so older saved summaries still load.
    public let mpg: Double?

    public init(trip: RecordedTrip, vehicleName: String) {
        self.tripID = trip.id
        self.vehicleName = vehicleName
        self.endedAt = trip.endedAt
        self.distanceMiles = trip.distanceMiles
        self.duration = trip.duration
        self.avgSpeedMph = trip.avgSpeedMph
        self.maxSpeedMph = trip.maxSpeedMph
        self.fuelUsedPercent = trip.fuelUsedPercent
        self.mpg = trip.mpg
    }

    /// "Trip complete".
    public var title: String { "Trip complete" }

    /// "12.4 mi in 28 min".
    public var headline: String {
        let miles = String(format: "%.1f", distanceMiles)
        let minutes = max(1, Int((duration / 60).rounded()))
        let time = minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
        return "\(miles) mi in \(time)"
    }

    /// The pop-up's big line: "11.9 mi · 28 min".
    public var cardTitle: String { headline.replacingOccurrences(of: " in ", with: " · ") }

    /// The pop-up's second line: "Isla · Avg 25 mph · 24 mpg · Ended 6:15 AM".
    public func cardDetail(timeZone: TimeZone = .current) -> String {
        var parts = [vehicleName]
        if let avg = avgSpeedMph { parts.append("Avg \(Int(avg.rounded())) mph") }
        if let mpg { parts.append("\(Int(mpg.rounded())) mpg") }
        parts.append("Ended \(Self.time(endedAt, timeZone: timeZone))")
        return parts.joined(separator: " · ")
    }

    /// Every number, for the Trip Log screen: ("Distance", "11.9 mi"), ...
    public func details(timeZone: TimeZone = .current) -> [(label: String, value: String)] {
        var rows: [(String, String)] = [("Distance", String(format: "%.1f mi", distanceMiles)),
                                         ("Time", headline.components(separatedBy: " in ").last ?? "")]
        if let avg = avgSpeedMph { rows.append(("Average", "\(Int(avg.rounded())) mph")) }
        if let top = maxSpeedMph { rows.append(("Top Speed", "\(Int(top.rounded())) mph")) }
        if let mpg { rows.append(("Fuel Economy", String(format: "%.1f mpg", mpg))) }
        if let fuel = fuelUsedPercent, fuel.rounded() >= 1 { rows.append(("Fuel Used", "\(Int(fuel.rounded()))% of a tank")) }
        rows.append(("Ended", Self.time(endedAt, timeZone: timeZone)))
        return rows
    }

    static func time(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }

    /// The full line for the alert: "Buddy: 12.4 mi in 28 min. Avg 27 mph, max 61 mph, 6% fuel."
    public var message: String {
        var extras: [String] = []
        if let avg = avgSpeedMph { extras.append("avg \(Int(avg.rounded())) mph") }
        if let top = maxSpeedMph { extras.append("max \(Int(top.rounded())) mph") }
        if let fuel = fuelUsedPercent, fuel.rounded() >= 1 { extras.append("\(Int(fuel.rounded()))% fuel") }
        if let mpg { extras.append("\(Int(mpg.rounded())) mpg") }
        var tail = extras.joined(separator: ", ")
        if let first = tail.first { tail = ". " + first.uppercased() + tail.dropFirst() }
        return "\(vehicleName): \(headline)\(tail)"
    }
}

public enum TripSummaryRules {
    /// A summary shows once. It waits as long as it takes for CarPlay to connect again.
    public static func shouldShow(_ summary: TripSummary, alreadyShown: UUID?) -> Bool {
        summary.tripID != alreadyShown
    }
}
