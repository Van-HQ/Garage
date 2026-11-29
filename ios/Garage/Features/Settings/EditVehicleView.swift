import SwiftUI
import GarageCore

/// Changes a vehicle's nickname and description. The odometer isn't here:
/// it only changes through logged readings.
struct EditVehicleView: View {
    @Environment(GarageStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let vehicle: Vehicle
    @State private var name: String
    @State private var make: String
    @State private var model: String
    @State private var year: String
    @State private var miles: String
    @State private var isSaving = false
    @State private var saveError: String?

    init(vehicle: Vehicle) {
        self.vehicle = vehicle
        _name = State(initialValue: vehicle.name)
        _make = State(initialValue: vehicle.make)
        _model = State(initialValue: vehicle.model)
        _year = State(initialValue: String(vehicle.year))
        _miles = State(initialValue: VehicleDetails.milesText(vehicle.avgDailyMiles))
    }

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
            }
            Section {
                field("Miles per day", text: $miles, keyboard: .decimalPad)
            } footer: {
                Text("Used to estimate when mileage-based service is due.\n\nTo change the odometer, log a mileage reading.")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Edit vehicle")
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
                    Button("Save") { save() }.disabled(details == nil)
                }
            }
        }
        .alert("Couldn't save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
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

    private func save() {
        guard let details, !isSaving else { return }
        isSaving = true
        Task {
            do {
                try await store.updateVehicle(vehicle, details: details)
                dismiss()
            } catch {
                saveError = error.localizedDescription
            }
            isSaving = false
        }
    }
}
