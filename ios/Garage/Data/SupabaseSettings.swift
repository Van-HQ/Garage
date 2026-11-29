import Foundation
import GarageCore
import Supabase

/// The Settings writes, mirroring src/app/settings/page.tsx and EditEntryModal.tsx. One difference
/// on purpose: the app never writes a vehicle's mileage. The database works it out from the logs.
extension SupabaseBackend {
    private struct ID: Decodable { let id: UUID }

    func addVehicle(_ vehicle: NewVehicle) async throws {
        let userID = try await currentUserID()
        struct Row: Encodable {
            let id: UUID
            let user_id: UUID
            let name: String
            let make: String
            let model: String
            let year: Int
            let avg_daily_miles: Double
            let sort_order: Int
        }
        let details = vehicle.details
        try await client.from("vehicles")
            .upsert(Row(id: vehicle.id, user_id: userID, name: details.name, make: details.make, model: details.model,
                        year: details.year, avg_daily_miles: details.avgDailyMiles, sort_order: vehicle.sortOrder),
                    returning: .minimal)
            .execute()
        if let mileage = vehicle.startingMileage, mileage > 0 {
            try await logTripMileage(id: vehicle.readingID, vehicleID: vehicle.id, mileage: mileage,
                                     note: "Starting mileage", recordedAt: Date())
        }
    }

    func deleteVehicle(id: UUID, photoPaths: [String]) async throws {
        let userID = try await currentUserID()
        let deleted: [ID] = try await client.from("vehicles")
            .delete().eq("id", value: id).select("id").execute().value
        guard !deleted.isEmpty else { throw BackendError.nothingDeleted }
        // The vehicle is gone either way; a file left behind is harmless.
        _ = try? await client.storage.from("manuals").remove(paths: [manualPath(userID, id)])
        if !photoPaths.isEmpty {
            _ = try? await client.storage.from("maintenance-photos").remove(paths: photoPaths)
        }
    }

    private func manualPath(_ userID: UUID, _ vehicleID: UUID) -> String {
        "\(userID.storagePathComponent)/\(vehicleID.storagePathComponent).pdf"
    }

    func uploadManual(vehicleID: UUID, pdf: Data) async throws {
        let userID = try await currentUserID()
        try await client.storage.from("manuals")
            .upload(manualPath(userID, vehicleID), data: pdf,
                    options: FileOptions(contentType: "application/pdf", upsert: true))
        try await setManualDate(Date(), vehicleID: vehicleID)
    }

    func removeManual(vehicleID: UUID) async throws {
        let userID = try await currentUserID()
        _ = try await client.storage.from("manuals").remove(paths: [manualPath(userID, vehicleID)])
        try await setManualDate(nil, vehicleID: vehicleID)
    }

    private func setManualDate(_ date: Date?, vehicleID: UUID) async throws {
        struct Patch: Encodable {
            let date: Date?
            enum Keys: String, CodingKey { case manual_uploaded_at }
            func encode(to encoder: Encoder) throws {
                var row = encoder.container(keyedBy: Keys.self)
                try row.encode(date, forKey: .manual_uploaded_at) // nil must be sent, to clear it
            }
        }
        let updated: [ID] = try await client.from("vehicles")
            .update(Patch(date: date)).eq("id", value: vehicleID).select("id").execute().value
        guard !updated.isEmpty else { throw BackendError.vehicleNotSaved }
    }

    func deleteMileageLog(id: UUID) async throws {
        let deleted: [ID] = try await client.from("mileage_logs")
            .delete().eq("id", value: id).select("id").execute().value
        guard !deleted.isEmpty else { throw BackendError.nothingDeleted }
    }

    /// Every column is sent, nils included, so clearing a field really clears it.
    private struct TypeRow: Encodable {
        let userID: UUID?
        let details: TypeDetails
        enum Keys: String, CodingKey { case user_id, vehicle_id, name, category, icon, interval_miles, interval_days }
        func encode(to encoder: Encoder) throws {
            var row = encoder.container(keyedBy: Keys.self)
            try row.encodeIfPresent(userID, forKey: .user_id)
            try row.encode(details.vehicleID, forKey: .vehicle_id)
            try row.encode(details.name, forKey: .name)
            try row.encode(details.category.rawValue, forKey: .category)
            try row.encode(details.icon, forKey: .icon)
            try row.encode(details.intervalMiles, forKey: .interval_miles)
            try row.encode(details.intervalDays, forKey: .interval_days)
        }
    }

    func saveType(_ details: TypeDetails, id: UUID?) async throws {
        guard let id else { return try await addTypes([details]) }
        let updated: [ID] = try await client.from("maintenance_types")
            .update(TypeRow(userID: nil, details: details)).eq("id", value: id).select("id").execute().value
        guard !updated.isEmpty else { throw BackendError.notSaved }
    }

    func addTypes(_ details: [TypeDetails]) async throws {
        let userID = try await currentUserID()
        try await client.from("maintenance_types")
            .insert(details.map { TypeRow(userID: userID, details: $0) }, returning: .minimal)
            .execute()
    }

    func deleteType(id: UUID) async throws {
        let deleted: [ID] = try await client.from("maintenance_types")
            .delete().eq("id", value: id).select("id").execute().value
        guard !deleted.isEmpty else { throw BackendError.nothingDeleted }
    }

    func setBaseline(typeID: UUID, mileage: Int?, date: Date?) async throws {
        struct Patch: Encodable {
            let mileage: Int?
            let date: Date?
            enum Keys: String, CodingKey { case baseline_mileage, baseline_date }
            func encode(to encoder: Encoder) throws {
                var row = encoder.container(keyedBy: Keys.self)
                try row.encode(mileage, forKey: .baseline_mileage)
                try row.encode(date, forKey: .baseline_date)
            }
        }
        let updated: [ID] = try await client.from("maintenance_types")
            .update(Patch(mileage: mileage, date: date)).eq("id", value: typeID).select("id").execute().value
        guard !updated.isEmpty else { throw BackendError.notSaved }
    }

    func updateMaintenanceLog(id: UUID, edit: LogEdit, newPhotos: [Data], removing: [MaintenancePhoto]) async throws -> Int {
        let userID = try await currentUserID()
        struct Patch: Encodable {
            let edit: LogEdit
            enum Keys: String, CodingKey { case maintenance_type_id, title, notes, cost, mileage_at, performed_at }
            func encode(to encoder: Encoder) throws {
                var row = encoder.container(keyedBy: Keys.self)
                try row.encode(edit.typeID, forKey: .maintenance_type_id)
                try row.encode(edit.title, forKey: .title)
                try row.encode(edit.notes, forKey: .notes)
                try row.encode(edit.cost, forKey: .cost)
                try row.encode(edit.mileage, forKey: .mileage_at)
                try row.encode(edit.performedAt, forKey: .performed_at)
            }
        }
        let updated: [ID] = try await client.from("maintenance_logs")
            .update(Patch(edit: edit)).eq("id", value: id).select("id").execute().value
        guard !updated.isEmpty else { throw BackendError.notSaved }

        for photo in removing {
            // The row first: a stray file is harmless, but a row without its file shows a broken photo.
            try await client.from("maintenance_photos").delete().eq("id", value: photo.id).execute()
            _ = try? await client.storage.from("maintenance-photos").remove(paths: [photo.storagePath])
        }
        return await uploadPhotos(newPhotos, logID: id, userID: userID)
    }
}
