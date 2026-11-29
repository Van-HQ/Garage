import Foundation

/// Keeps one vehicle first, so it is the default pick on every screen, even after a rename.
public enum DefaultVehicle {
    /// Only used until the vehicle's id has been saved: the truck's current and former nicknames.
    static let names = ["isla", "buddy"]

    /// The id to keep first. The saved one wins while that vehicle exists; otherwise it is found by name.
    public static func id(in vehicles: [Vehicle], saved: UUID?) -> UUID? {
        if let saved, vehicles.contains(where: { $0.id == saved }) { return saved }
        for name in names {
            if let match = vehicles.first(where: { $0.name.trimmingCharacters(in: .whitespaces).lowercased() == name }) {
                return match.id
            }
        }
        return nil
    }

    /// The default vehicle first; the rest keep their order.
    public static func first(_ vehicles: [Vehicle], saved: UUID?) -> [Vehicle] {
        let pinned = id(in: vehicles, saved: saved)
        return vehicles.filter { $0.id == pinned } + vehicles.filter { $0.id != pinned }
    }
}
