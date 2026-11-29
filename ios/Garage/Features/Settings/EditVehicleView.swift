import SwiftUI
import GarageCore

/// Adds a vehicle, or changes one. An existing vehicle's odometer isn't here:
/// it only changes through logged readings.
struct EditVehicleView: View {
    @Environment(GarageStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @Environment(TripController.self) private var trips

    /// Nil when adding.
    private let vehicle: Vehicle?
    /// Kept for the life of the form, so saving again after a failure can't add the vehicle twice.
    @State private var newIDs = (vehicle: UUID(), reading: UUID())
    @State private var mileage = ""
    @State private var manualToUpload: Vehicle?
    @State private var manualBusy = false
    @State private var confirmingManualRemoval = false
    @State private var confirmingDelete = false
    @State private var name: String
    @State private var make: String
    @State private var model: String
    @State private var year: String
    @State private var miles: String
    @State private var isSaving = false
    @State private var saveError: String?

    init(vehicle: Vehicle?) {
        self.vehicle = vehicle
        _name = State(initialValue: vehicle?.name ?? "")
        _make = State(initialValue: vehicle?.make ?? "Toyota")
        _model = State(initialValue: vehicle?.model ?? "")
        _year = State(initialValue: String(vehicle?.year ?? Calendar.current.component(.year, from: Date())))
        _miles = State(initialValue: VehicleDetails.milesText(vehicle?.avgDailyMiles ?? 25))
    }

    /// The loaded copy, so an uploaded or removed manual shows straight away.
    private var current: Vehicle? {
        store.vehicles.first { $0.id == vehicle?.id }
    }

    private var canSave: Bool { details != nil && parseMileage(mileage) != nil }

    private var details: VehicleDetails? {
        VehicleDetails(name: name, make: make, model: model, year: year, avgDailyMiles: miles)
    }

    var body: some View {
        Form {
            Section {
                field("Nickname", text: $name)
                field("Year", text: $year, keyboard: .numberPad)
                field("Make", text: $make)
                field("Model", text: $model)
                if vehicle == nil {
                    field("Current mileage", text: $mileage, keyboard: .numberPad)
                }
            }
            Section {
                field("Miles per day", text: $miles, keyboard: .decimalPad)
            } footer: {
                Text(vehicle == nil ? "Used to estimate when mileage-based service is due."
                     : "Used to estimate when mileage-based service is due.\n\nTo change the odometer, log a mileage reading.")
            }
            if let current {
                manualSection(current)
                Section {
                    Button("Delete vehicle", role: .destructive) { confirmingDelete = true }
                        .disabled(isSaving)
                }
            }
        }
        .manualImporter(for: $manualToUpload, busy: $manualBusy)
        .confirmationDialog("Delete \(current?.name ?? "this vehicle")?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete vehicle", role: .destructive) { deleteVehicle() }
        } message: {
            Text("Its service history, photos, mileage readings, trips and manual are deleted too. This can't be undone.")
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(vehicle == nil ? "New vehicle" : "Edit vehicle")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }.disabled(isSaving)
            }
            ToolbarItem(placement: .confirmationAction) {
                if isSaving {
                    ProgressView()
                } else {
                    Button("Save") { save() }.disabled(!canSave)
                }
            }
        }
        .alert("That didn't work", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }

    private func field(_ title: String, text: Binding<String>, keyboard: UIKeyboardType = .default) -> some View {
        LabeledContent(title) {
            TextField(title, text: text)
                .multilineTextAlignment(.trailing)
                .keyboardType(keyboard)
                .autocorrectionDisabled()
        }
    }

    private func manualSection(_ vehicle: Vehicle) -> some View {
        Section("Owners Manual") {
            if manualBusy {
                ProgressView()
            } else if let added = vehicle.manualUploadedAt {
                LabeledContent("Added", value: added.mediumDay)
                Button("Replace PDF") { manualToUpload = vehicle }
                Button("Remove manual", role: .destructive) { confirmingManualRemoval = true }
            } else {
                Button("Upload PDF") { manualToUpload = vehicle }
            }
        }
        .confirmationDialog("Remove this manual?", isPresented: $confirmingManualRemoval, titleVisibility: .visible) {
            Button("Remove manual", role: .destructive) { removeManual(vehicle) }
        }
    }

    private func removeManual(_ vehicle: Vehicle) {
        manualBusy = true
        Task {
            do { try await store.change { try await $0.removeManual(vehicleID: vehicle.id) } }
            catch { saveError = error.localizedDescription }
            manualBusy = false
        }
    }

    private func deleteVehicle() {
        guard let current, !isSaving else { return }
        isSaving = true
        Task {
            do {
                try await store.delete(current)
                await trips.forget(vehicleID: current.id)
                dismiss()
            } catch {
                saveError = error.localizedDescription
            }
            isSaving = false
        }
    }

    private func save() {
        guard let details, let reading = parseMileage(mileage), !isSaving else { return }
        isSaving = true
        Task {
            do {
                if let vehicle {
                    try await store.updateVehicle(vehicle, details: details)
                } else {
                    let new = NewVehicle(id: newIDs.vehicle, readingID: newIDs.reading, details: details, startingMileage: reading,
                                         sortOrder: (store.vehicles.map(\.sortOrder).max() ?? -1) + 1)
                    try await store.change { try await $0.addVehicle(new) }
                }
                dismiss()
            } catch {
                saveError = error.localizedDescription
            }
            isSaving = false
        }
    }
}
