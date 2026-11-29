import Foundation

private func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

/// A whole number typed by hand ("41,230" is fine). Blank is nil; anything else wrong is `.some(nil)`.
private func optionalCount(_ text: String) -> Int?? {
    let clean = trimmed(text).replacingOccurrences(of: ",", with: "")
    if clean.isEmpty { return .some(nil) }
    guard let number = Int(clean), (0...10_000_000).contains(number) else { return nil }
    return .some(number)
}

public extension MaintenanceCategory {
    /// The icon name the web app saves for each category (MAINTENANCE_CATEGORIES in types.ts).
    var iconKey: String {
        switch self {
        case .oil: "droplet"
        case .tires: "circle-dot"
        case .wash: "sparkles"
        case .upgrade: "wand-2"
        case .inspection: "clipboard-check"
        case .custom: "wrench"
        }
    }
}

/// A maintenance item as it is saved.
public struct TypeDetails: Equatable, Sendable {
    public var name: String
    public var category: MaintenanceCategory
    public var intervalMiles: Int?
    public var intervalDays: Int?
    /// Nil applies to every vehicle.
    public var vehicleID: UUID?
    public var icon: String { category.iconKey }

    /// Nil if an interval isn't a number above zero. A blank name takes the category's name, as on the web.
    public init?(name: String, category: MaintenanceCategory, intervalMiles: String, intervalDays: String, vehicleID: UUID?) {
        guard let miles = optionalCount(intervalMiles), let days = optionalCount(intervalDays),
              miles != 0, days != 0 else { return nil }
        let name = trimmed(name)
        self.name = name.isEmpty ? category.label : name
        self.category = category
        self.intervalMiles = miles
        self.intervalDays = days
        self.vehicleID = vehicleID
    }
}

/// A ready-made maintenance item, copied from the web app's lists.
public struct MaintenancePreset: Equatable, Identifiable, Sendable {
    public let name: String
    public let category: MaintenanceCategory
    public let intervalMiles: Int?
    public let intervalDays: Int?
    public var id: String { name }

    init(_ name: String, _ category: MaintenanceCategory, miles: Int? = nil, days: Int? = nil) {
        self.name = name; self.category = category; intervalMiles = miles; intervalDays = days
    }

    public func details(vehicleID: UUID?) -> TypeDetails {
        TypeDetails(name: name, category: category, intervalMiles: intervalMiles.map(String.init) ?? "",
                    intervalDays: intervalDays.map(String.init) ?? "", vehicleID: vehicleID)!
    }

    /// The ones that wouldn't double up an item already covering any of the same vehicles.
    public static func missing(_ presets: [MaintenancePreset], from existing: [MaintenanceType], vehicleID: UUID?) -> [MaintenancePreset] {
        presets.filter { preset in
            !existing.contains { type in
                type.name.compare(preset.name, options: .caseInsensitive) == .orderedSame
                    && (type.vehicleID == nil || vehicleID == nil || type.vehicleID == vehicleID)
            }
        }
    }

    /// General starting points, not from a manufacturer.
    public static let common: [MaintenancePreset] = [
        .init("Oil Change", .oil, miles: 5000, days: 180),
        .init("Tire Rotation", .tires, miles: 6000),
        .init("Cabin Air Filter", .custom, miles: 15000, days: 365),
        .init("Engine Air Filter", .custom, miles: 15000),
        .init("Brake Fluid Flush", .inspection, miles: 30000, days: 730),
        .init("Wheel Alignment", .inspection, miles: 12000),
        .init("Spark Plugs", .custom, miles: 30000),
        .init("Transmission Fluid", .custom, miles: 30000),
        .init("Battery Check", .inspection, days: 365),
        .init("Wiper Blades", .custom, days: 365),
    ]

    /// From the web app's list, based on Toyota's 2024 Tacoma maintenance guide (Car Wash is a personal default).
    public static let tacoma2024: [MaintenancePreset] = [
        .init("Oil & Filter Change", .oil, miles: 10000, days: 365),
        .init("Tire Rotation", .tires, miles: 5000, days: 180),
        .init("Brake Inspection", .inspection, miles: 5000, days: 180),
        .init("Cabin Air Filter", .custom, miles: 30000),
        .init("Engine Air Filter", .custom, miles: 30000),
        .init("Spark Plugs", .custom, miles: 40000, days: 1460),
        .init("Car Wash", .wash, days: 14),
    ]
}

/// Changes to a service already logged.
public struct LogEdit: Equatable, Sendable {
    public var typeID: UUID?
    public var title: String
    public var notes: String
    public var cost: Double?
    public var mileage: Int
    public var performedAt: Date

    /// Nil if the odometer is missing or wrong, or the cost isn't zero or more.
    public init?(typeID: UUID?, title: String, notes: String, cost: String, mileage: String, performedAt: Date) {
        guard let reading = optionalCount(mileage), let miles = reading else { return nil }
        let costText = trimmed(cost).replacingOccurrences(of: ",", with: ".")
        if costText.isEmpty {
            self.cost = nil
        } else {
            guard let value = Double(costText), value.isFinite, value >= 0 else { return nil }
            self.cost = value
        }
        self.typeID = typeID
        self.title = title
        self.notes = trimmed(notes)
        self.mileage = miles
        self.performedAt = performedAt
    }
}

/// A typed odometer or starting mileage: blank is allowed and means "none".
public func parseMileage(_ text: String) -> Int?? { optionalCount(text) }
