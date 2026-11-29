import Foundation
import GarageCore

/// A vehicle being added. The ids are chosen up front, so trying again after a failure can't make two.
struct NewVehicle: Sendable {
    var id = UUID()
    var readingID = UUID()
    var details: VehicleDetails
    var startingMileage: Int?
    var sortOrder: Int
}

/// What the app can change from Settings and the history screens, as the web app does.
protocol SettingsBackend: Sendable {
    func addVehicle(_ vehicle: NewVehicle) async throws
    /// The database removes the vehicle's history; `photoPaths` are its photo files.
    func deleteVehicle(id: UUID, photoPaths: [String]) async throws
    func uploadManual(vehicleID: UUID, pdf: Data) async throws
    func removeManual(vehicleID: UUID) async throws
    func deleteMileageLog(id: UUID) async throws
    /// Adds the item, or changes the one with `id`.
    func saveType(_ details: TypeDetails, id: UUID?) async throws
    func addTypes(_ details: [TypeDetails]) async throws
    func deleteType(id: UUID) async throws
    /// Where an item with no history starts counting from.
    func setBaseline(typeID: UUID, mileage: Int?, date: Date?) async throws
    /// Saves the changes, removes and adds photos. Returns how many new photos failed to upload.
    func updateMaintenanceLog(id: UUID, edit: LogEdit, newPhotos: [Data], removing: [MaintenancePhoto]) async throws -> Int
}
