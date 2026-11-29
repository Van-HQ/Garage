import SwiftUI
import PhotosUI
import GarageCore

/// Changes a logged service, including its photos. Nothing is saved or removed until Save.
struct EditLogView: View {
    @Environment(GarageStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let log: MaintenanceLog

    private struct NewPhoto: Identifiable {
        let id = UUID()
        let jpeg: Data
        let thumbnail: UIImage
    }

    @State private var typeID: UUID?
    @State private var mileage: String
    @State private var date: Date
    @State private var cost: String
    @State private var notes: String
    @State private var removed: Set<UUID> = []
    @State private var added: [NewPhoto] = []
    @State private var picked: [PhotosPickerItem] = []
    @State private var loadingPhotos = false
    @State private var photoURLs: [String: URL] = [:]
    @State private var isSaving = false
    @State private var problem: String?
    @State private var failedPhotos = 0

    init(log: MaintenanceLog) {
        self.log = log
        _typeID = State(initialValue: log.maintenanceTypeID)
        _mileage = State(initialValue: String(log.mileageAt))
        _date = State(initialValue: log.performedAt)
        _cost = State(initialValue: log.cost.map { VehicleDetails.milesText($0) } ?? "")
        _notes = State(initialValue: log.notes ?? "")
    }

    private var types: [MaintenanceType] {
        store.snapshot.types.filter { $0.vehicleID == nil || $0.vehicleID == log.vehicleID }
    }

    private var edit: LogEdit? {
        // The title follows the type, and stays as it was without one (as on the web).
        let title = types.first { $0.id == typeID }?.name ?? log.title
        // A day picked again keeps the original time; a new day is saved as noon.
        let calendar = Calendar.current
        let when = calendar.isDate(date, inSameDayAs: log.performedAt) ? log.performedAt
            : calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        return LogEdit(typeID: typeID, title: title, notes: notes, cost: cost, mileage: mileage, performedAt: when)
    }

    var body: some View {
        let existing = store.photos(for: log).filter { !removed.contains($0.id) }
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $typeID) {
                        Text("None").tag(UUID?.none)
                        ForEach(types) { Text($0.name).tag(Optional($0.id)) }
                    }
                    LabeledContent("Odometer") {
                        TextField("Miles", text: $mileage).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                    DatePicker("Date", selection: $date, in: ...max(Date(), log.performedAt), displayedComponents: .date)
                    LabeledContent("Cost ($)") {
                        TextField("None", text: $cost).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                }
                Section("Notes") {
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(2...6)
                }
                Section("Photos") {
                    if !existing.isEmpty || !added.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(spacing: 14) {
                                ForEach(existing) { photo in
                                    tile(remove: { removed.insert(photo.id) }) {
                                        AsyncImage(url: photoURLs[photo.storagePath]) { $0.resizable().scaledToFill() } placeholder: {
                                            Image(systemName: "photo").foregroundStyle(Theme.muted)
                                        }
                                    }
                                }
                                ForEach(added) { photo in
                                    tile(remove: { added.removeAll { $0.id == photo.id } }) {
                                        Image(uiImage: photo.thumbnail).resizable().scaledToFill()
                                    }
                                }
                            }
                            .padding(.vertical, 8)
                        }
                    }
                    if loadingPhotos {
                        ProgressView()
                    } else {
                        PhotosPicker("Add photos", selection: $picked, maxSelectionCount: 8, matching: .images)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(isSaving) }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving { ProgressView() } else { Button("Save") { save() }.disabled(edit == nil || loadingPhotos) }
                }
            }
            .onChange(of: picked) { _, items in add(items) }
            .task {
                let paths = store.photos(for: log).map(\.storagePath)
                if !paths.isEmpty { photoURLs = (try? await store.backend.photoURLs(for: paths)) ?? [:] }
            }
            .problemAlert($problem)
            .alert("Saved, but \(failedPhotos) photo(s) didn't upload", isPresented: Binding(get: { failedPhotos > 0 }, set: { if !$0 { failedPhotos = 0; dismiss() } })) {
                Button("OK", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled(isSaving)
    }

    private func tile<Content: View>(remove: @escaping () -> Void, @ViewBuilder image: () -> Content) -> some View {
        image()
            .frame(width: 72, height: 72)
            .background(Theme.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Button(action: remove) {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.7))
                }
                .buttonStyle(.borderless)
                .offset(x: 6, y: -6)
                .accessibilityLabel("Remove photo")
            }
    }

    private func add(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        loadingPhotos = true
        Task {
            var unreadable = 0
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let prepared = UIImage(data: data)?.preparedForUpload() {
                    added.append(NewPhoto(jpeg: prepared.jpeg, thumbnail: prepared.thumbnail))
                } else {
                    unreadable += 1
                }
            }
            picked = []
            loadingPhotos = false
            if unreadable > 0 { problem = "\(unreadable) photo(s) couldn't be read." }
        }
    }

    private func save() {
        guard let edit, !isSaving else { return }
        isSaving = true
        let removing = store.photos(for: log).filter { removed.contains($0.id) }
        let uploads = added.map(\.jpeg)
        Task {
            do {
                var failed = 0
                try await store.change {
                    failed = try await $0.updateMaintenanceLog(id: log.id, edit: edit, newPhotos: uploads, removing: removing)
                }
                if failed > 0 { failedPhotos = failed } else { dismiss() }
            } catch {
                problem = error.localizedDescription
            }
            isSaving = false
        }
    }
}
