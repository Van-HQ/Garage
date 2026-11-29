import Foundation
import GarageCore
import Observation

/// The app's single source of loaded data. Views read `snapshot` and call
/// `refresh()`; writes go through here so the data reloads afterwards.
@MainActor
@Observable
final class GarageStore {
    private(set) var snapshot = GarageSnapshot()
    private(set) var hasLoaded = false
    private(set) var isLoading = false
    var loadError: String?
    /// Trouble codes the car reported that are still open. Empty if the tables aren't set up.
    private(set) var openCodes: [OpenTroubleCode] = []

    let backend: GarageBackend

    init(backend: GarageBackend) {
        self.backend = backend
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            snapshot = try await backend.loadSnapshot()
            rememberDefaultVehicle()
            loadError = nil
            hasLoaded = true
            await refreshOpenCodes()
        } catch is CancellationError {
            // A newer refresh replaced this one.
        } catch {
            loadError = error.localizedDescription
        }
    }

    /// Clears everything on sign-out so the next account never sees stale rows.
    func reset() {
        snapshot = GarageSnapshot()
        hasLoaded = false
        loadError = nil
        openCodes = []
    }

    /// A bonus on top of the main data: if the OBD tables are missing, the rest of the app still works.
    func refreshOpenCodes() async {
        openCodes = (try? await backend.loadOpenTroubleCodes()) ?? []
    }

    func openCodes(for vehicle: Vehicle) -> [String] {
        openCodes.filter { $0.vehicleID == vehicle.id }.map(\.code).sorted()
    }

    func logMaintenance(_ draft: MaintenanceDraft, photos: [Data]) async throws -> Int {
        let failedPhotos = try await backend.logMaintenance(draft, photos: photos)
        await refresh()
        return failedPhotos
    }

    func updateVehicle(_ vehicle: Vehicle, details: VehicleDetails) async throws {
        try await backend.updateVehicle(id: vehicle.id, details: details)
        await refresh()
    }

    func logMileage(_ draft: MileageDraft) async throws {
        try await backend.logMileage(draft)
        await refresh()
    }

    /// Makes one Settings change, then reloads. Reloads after a failure too, in case part of it saved.
    func change(_ write: (GarageBackend) async throws -> Void) async throws {
        do {
            try await write(backend)
        } catch {
            await refresh()
            throw error
        }
        await refresh()
    }

    func delete(_ vehicle: Vehicle) async throws {
        let logIDs = Set(snapshot.logs.filter { $0.vehicleID == vehicle.id }.map(\.id))
        let paths = snapshot.photos.filter { logIDs.contains($0.maintenanceLogID) }.map(\.storagePath)
        try await change { try await $0.deleteVehicle(id: vehicle.id, photoPaths: paths) }
    }

    func delete(_ log: MaintenanceLog) async throws {
        try await backend.deleteMaintenanceLog(id: log.id, photoPaths: photos(for: log).map(\.storagePath))
        await refresh()
    }

    // MARK: Derived data

    /// The truck comes first everywhere, so it is the default pick on every screen; the rest keep their order.
    var vehicles: [Vehicle] {
        DefaultVehicle.first(snapshot.vehicles, saved: Self.savedDefaultVehicleID)
    }

    private static let defaultVehicleKey = "vehicles.defaultID"

    private static var savedDefaultVehicleID: UUID? {
        UserDefaults.standard.string(forKey: defaultVehicleKey).flatMap(UUID.init(uuidString:))
    }

    /// Saved by id as soon as the truck is found, so renaming it later changes nothing.
    private func rememberDefaultVehicle() {
        guard let id = DefaultVehicle.id(in: snapshot.vehicles, saved: Self.savedDefaultVehicleID) else { return }
        UserDefaults.standard.set(id.uuidString, forKey: Self.defaultVehicleKey)
    }

    func types(for vehicle: Vehicle) -> [MaintenanceType] {
        snapshot.types.filter { $0.vehicleID == nil || $0.vehicleID == vehicle.id }
    }

    func status(for vehicle: Vehicle, now: Date = Date()) -> [MaintenanceStatusItem] {
        computeMaintenanceStatus(vehicle: vehicle, types: snapshot.types, logs: snapshot.logs, now: now)
    }

    func trend(for vehicle: Vehicle) -> [TrendPoint] {
        computeMileageTrend(vehicle: vehicle, logs: snapshot.logs, mileageLogs: snapshot.mileageLogs)
    }

    func logs(for vehicle: Vehicle) -> [MaintenanceLog] {
        snapshot.logs.filter { $0.vehicleID == vehicle.id }
    }

    func photos(for log: MaintenanceLog) -> [MaintenancePhoto] {
        snapshot.photos.filter { $0.maintenanceLogID == log.id }
    }

    func type(for log: MaintenanceLog) -> MaintenanceType? {
        guard let id = log.maintenanceTypeID else { return nil }
        return snapshot.types.first { $0.id == id }
    }
}
