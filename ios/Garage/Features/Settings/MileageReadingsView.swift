import SwiftUI
import GarageCore

/// Odometer check-ins, newest first. A wrong one can be deleted.
struct MileageReadingsView: View {
    @Environment(GarageStore.self) private var store
    @State private var doomed: MileageLog?
    @State private var problem: String?

    var body: some View {
        List {
            ForEach(store.snapshot.mileageLogs) { reading in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(reading.mileage.grouped) mi").font(.system(size: 16, weight: .semibold)).monospacedDigit()
                    Text(detail(reading)).font(.footnote).foregroundStyle(Theme.muted)
                }
                .swipeActions {
                    Button("Delete") { doomed = reading }.tint(.red)
                }
            }
        }
        .overlay {
            if store.snapshot.mileageLogs.isEmpty { ContentUnavailableView("No readings", systemImage: "gauge") }
        }
        .navigationTitle("Mileage readings")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete this reading?", isPresented: Binding(get: { doomed != nil }, set: { if !$0 { doomed = nil } }),
                            titleVisibility: .visible, presenting: doomed) { reading in
            Button("Delete \(reading.mileage.grouped) mi", role: .destructive) { delete(reading) }
        } message: { _ in
            Text("The odometer is worked out again from what's left.")
        }
        .problemAlert($problem)
    }

    private func detail(_ reading: MileageLog) -> String {
        let name = store.vehicles.first { $0.id == reading.vehicleID }?.name ?? "Vehicle"
        let note = reading.note.flatMap { $0.isEmpty ? nil : $0 }
        return [name, reading.recordedAt.mediumDay, note].compactMap { $0 }.joined(separator: " · ")
    }

    private func delete(_ reading: MileageLog) {
        Task {
            do { try await store.change { try await $0.deleteMileageLog(id: reading.id) } }
            catch { problem = error.localizedDescription }
        }
    }
}

extension View {
    func problemAlert(_ message: Binding<String?>) -> some View {
        alert("That didn't work", isPresented: Binding(get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
