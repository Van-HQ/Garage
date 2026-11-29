import SwiftUI
import UniformTypeIdentifiers
import GarageCore

extension View {
    /// Picks a PDF and uploads it as this vehicle's manual. `busy` is true while it uploads.
    func manualImporter(for vehicle: Binding<Vehicle?>, busy: Binding<Bool>) -> some View {
        modifier(ManualImporter(vehicle: vehicle, busy: busy))
    }
}

private struct ManualImporter: ViewModifier {
    @Environment(GarageStore.self) private var store
    @Binding var vehicle: Vehicle?
    @Binding var busy: Bool
    @State private var target: Vehicle?
    @State private var picking = false
    @State private var problem: String?

    func body(content: Content) -> some View {
        content
            .onChange(of: vehicle) { _, chosen in
                guard let chosen else { return }
                target = chosen
                vehicle = nil
                picking = true
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.pdf]) { result in
                guard let target else { return }
                switch result {
                case .success(let url): upload(url, to: target)
                case .failure(let error): problem = error.localizedDescription
                }
            }
            .alert("Couldn't upload the manual", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
    }

    private func upload(_ url: URL, to vehicle: Vehicle) {
        busy = true
        Task {
            defer { busy = false }
            do {
                // A file picked outside the app has to be opened this way.
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                try await store.change { try await $0.uploadManual(vehicleID: vehicle.id, pdf: data) }
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}
