import SwiftUI
import GarageCore

/// The maintenance items being tracked: add, change, delete, or start from a ready-made list.
struct MaintenanceTypesView: View {
    @Environment(GarageStore.self) private var store
    @State private var editing: Editing?
    @State private var presetList: PresetList?
    @State private var doomed: MaintenanceType?
    @State private var problem: String?

    private struct Editing: Identifiable {
        let id = UUID()
        var type: MaintenanceType?
    }

    enum PresetList: String, Identifiable {
        case tacoma, common
        var id: String { rawValue }
        var title: String { self == .tacoma ? "2024 Tacoma schedule" : "Common services" }
        var presets: [MaintenancePreset] { self == .tacoma ? MaintenancePreset.tacoma2024 : MaintenancePreset.common }
    }

    var body: some View {
        List {
            ForEach(store.snapshot.types) { type in
                Button { editing = Editing(type: type) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(type.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.foreground)
                        Text(detail(type)).font(.footnote).foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .swipeActions {
                    Button("Delete") { doomed = type }.tint(.red)
                }
            }
        }
        .overlay {
            if store.snapshot.types.isEmpty { ContentUnavailableView("No maintenance items", systemImage: "wrench") }
        }
        .navigationTitle("Maintenance types")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("New item") { editing = Editing() }
                    Button(PresetList.tacoma.title) { presetList = .tacoma }
                    Button(PresetList.common.title) { presetList = .common }
                } label: { Image(systemName: "plus") }
                .accessibilityLabel("Add")
                .disabled(store.vehicles.isEmpty)
            }
        }
        .sheet(item: $editing) { TypeFormView(type: $0.type).appliesAppearance() }
        .sheet(item: $presetList) { PresetPickerView(list: $0).appliesAppearance() }
        .confirmationDialog("Delete this item?", isPresented: Binding(get: { doomed != nil }, set: { if !$0 { doomed = nil } }),
                            titleVisibility: .visible, presenting: doomed) { type in
            Button("Delete \(type.name)", role: .destructive) { delete(type) }
        } message: { _ in
            Text("Services already logged are kept, but lose this type.")
        }
        .problemAlert($problem)
    }

    private func detail(_ type: MaintenanceType) -> String {
        var parts: [String] = []
        if let miles = type.intervalMiles { parts.append("\(miles.grouped) mi") }
        if let days = type.intervalDays { parts.append("\(days) days") }
        if parts.isEmpty { parts.append("No reminder") }
        parts.append(type.vehicleID.map { id in store.vehicles.first { $0.id == id }?.name ?? "Vehicle" } ?? "All vehicles")
        return parts.joined(separator: " · ")
    }

    private func delete(_ type: MaintenanceType) {
        Task {
            do { try await store.change { try await $0.deleteType(id: type.id) } }
            catch { problem = error.localizedDescription }
        }
    }
}

/// "All vehicles" or one of them.
private struct AppliesToPicker: View {
    @Environment(GarageStore.self) private var store
    @Binding var vehicleID: UUID?

    var body: some View {
        Picker("Applies to", selection: $vehicleID) {
            Text("All vehicles").tag(UUID?.none)
            ForEach(store.vehicles) { Text($0.name).tag(Optional($0.id)) }
        }
    }
}

private struct TypeFormView: View {
    @Environment(GarageStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let type: MaintenanceType?

    @State private var name: String
    @State private var category: MaintenanceCategory
    @State private var miles: String
    @State private var days: String
    @State private var vehicleID: UUID?
    @State private var isSaving = false
    @State private var problem: String?

    init(type: MaintenanceType?) {
        self.type = type
        _name = State(initialValue: type?.name ?? "")
        _category = State(initialValue: type?.category ?? .custom)
        _miles = State(initialValue: type?.intervalMiles.map(String.init) ?? "")
        _days = State(initialValue: type?.intervalDays.map(String.init) ?? "")
        _vehicleID = State(initialValue: type?.vehicleID)
    }

    private var details: TypeDetails? {
        TypeDetails(name: name, category: category, intervalMiles: miles, intervalDays: days, vehicleID: vehicleID)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Category", selection: $category) {
                        ForEach(MaintenanceCategory.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    LabeledContent("Name") {
                        TextField(category.label, text: $name).multilineTextAlignment(.trailing)
                    }
                }
                Section {
                    LabeledContent("Every (miles)") {
                        TextField("None", text: $miles).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Every (days)") {
                        TextField("None", text: $days).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                }
                Section { AppliesToPicker(vehicleID: $vehicleID) }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(type == nil ? "New item" : "Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(isSaving) }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving { ProgressView() } else { Button("Save") { save() }.disabled(details == nil) }
                }
            }
            .problemAlert($problem)
        }
    }

    private func save() {
        guard let details, !isSaving else { return }
        isSaving = true
        Task {
            do {
                try await store.change { try await $0.saveType(details, id: type?.id) }
                dismiss()
            } catch {
                problem = error.localizedDescription
            }
            isSaving = false
        }
    }
}

private struct PresetPickerView: View {
    @Environment(GarageStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let list: MaintenanceTypesView.PresetList

    @State private var vehicleID: UUID?
    @State private var skipped: Set<String> = []
    @State private var isSaving = false
    @State private var problem: String?

    /// Items already covered are left out, so adding a list can't double them up.
    private var available: [MaintenancePreset] {
        MaintenancePreset.missing(list.presets, from: store.snapshot.types, vehicleID: vehicleID)
    }

    private var chosen: [MaintenancePreset] { available.filter { !skipped.contains($0.id) } }

    var body: some View {
        NavigationStack {
            Form {
                Section { AppliesToPicker(vehicleID: $vehicleID) }
                Section {
                    if available.isEmpty { Text("You already have all of these.").foregroundStyle(Theme.muted) }
                    ForEach(available) { preset in
                        Button {
                            if skipped.contains(preset.id) { skipped.remove(preset.id) } else { skipped.insert(preset.id) }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name).foregroundStyle(Theme.foreground)
                                    Text(interval(preset)).font(.footnote).foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                Image(systemName: skipped.contains(preset.id) ? "circle" : "checkmark.circle.fill")
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                    }
                }
            }
            .navigationTitle(list.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(isSaving) }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving { ProgressView() } else { Button("Add \(chosen.count)") { save() }.disabled(chosen.isEmpty) }
                }
            }
            .problemAlert($problem)
        }
    }

    private func interval(_ preset: MaintenancePreset) -> String {
        [preset.intervalMiles.map { "\($0.grouped) mi" }, preset.intervalDays.map { "\($0) days" }]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        let details = chosen.map { $0.details(vehicleID: vehicleID) }
        Task {
            do {
                try await store.change { try await $0.addTypes(details) }
                dismiss()
            } catch {
                problem = error.localizedDescription
            }
            isSaving = false
        }
    }
}
