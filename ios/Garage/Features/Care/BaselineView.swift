import SwiftUI
import GarageCore

/// Where an item with no history starts counting from.
struct BaselineView: View {
    @Environment(GarageStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let type: MaintenanceType

    @State private var mileage: String
    @State private var date: Date
    @State private var isSaving = false
    @State private var problem: String?

    init(type: MaintenanceType) {
        self.type = type
        _mileage = State(initialValue: type.baselineMileage.map(String.init) ?? "")
        _date = State(initialValue: type.baselineDate ?? type.createdAt)
    }

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("Starting mileage") {
                    TextField("0", text: $mileage).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                }
                DatePicker("Starting date", selection: $date, in: ...max(Date(), date), displayedComponents: .date)
            }
            .navigationTitle(type.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(isSaving) }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving { ProgressView() } else { Button("Save") { save() }.disabled(parseMileage(mileage) == nil) }
                }
            }
            .problemAlert($problem)
        }
        .presentationDetents([.medium])
    }

    private func save() {
        guard let reading = parseMileage(mileage), !isSaving else { return }
        isSaving = true
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        Task {
            do {
                try await store.change { try await $0.setBaseline(typeID: type.id, mileage: reading, date: noon) }
                dismiss()
            } catch {
                problem = error.localizedDescription
            }
            isSaving = false
        }
    }
}
