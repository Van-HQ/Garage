import SwiftUI
import GarageCore

/// Stored trouble codes with plain-English explanations, and a way to clear them.
struct TroubleCodesView: View {
    @Environment(OBDSession.self) private var obd
    @Environment(TripController.self) private var trips
    @Environment(GarageStore.self) private var store

    private enum Phase: Equatable {
        case loading
        case loaded([TroubleCodeInfo])
        case failed(String)
    }

    @State private var phase: Phase = .loading
    @State private var confirmingClear = false
    @State private var isClearing = false
    @State private var freezeFrame: FreezeFrame?
    @State private var readiness: [ReadinessMonitor] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch phase {
                case .loading:
                    ProgressView("Reading codes…")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                case .failed(let message):
                    ContentUnavailableView {
                        Label("Couldn't read codes", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(message)
                    } actions: {
                        Button("Try again") { Task { await load() } }
                    }
                case .loaded(let codes) where codes.isEmpty:
                    ContentUnavailableView(
                        "No stored codes",
                        systemImage: "checkmark.seal",
                        description: Text("The vehicle isn't reporting any trouble codes.")
                    )
                    .padding(.top, 30)
                    readinessSection
                case .loaded(let codes):
                    ForEach(codes) { info in
                        Panel {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(info.code)
                                    .font(.system(.footnote, design: .monospaced).weight(.semibold))
                                    .foregroundStyle(Theme.statusSoon)
                                Text(info.title)
                                    .font(.headline)
                                    .foregroundStyle(Theme.foreground)
                                Text(info.explanation)
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.muted)
                                if let freezeFrame, freezeFrame.code == info.code {
                                    snapshot(freezeFrame)
                                }
                            }
                        }
                    }

                    readinessSection

                    Button(role: .destructive) {
                        confirmingClear = true
                    } label: {
                        HStack(spacing: 8) {
                            if isClearing { ProgressView() }
                            Text("Clear codes")
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.bordered)
                    .disabled(isClearing)

                    Text("Clearing turns off the check-engine light and resets the emissions readiness monitors, which take a few days of driving to complete again. If the fault isn't fixed, the code comes back.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(Theme.background)
        .navigationTitle("Trouble Codes")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog("Clear all stored codes?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Clear codes", role: .destructive) { Task { await clear() } }
        } message: {
            Text("Do this with the engine off and the ignition on. This can't be undone.")
        }
    }

    private func snapshot(_ frame: FreezeFrame) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(Theme.hairline).padding(.vertical, 8)
            Text("Snapshot when the code was set")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.muted)
                .padding(.bottom, 4)
            ForEach(frame.values, id: \.pid) { item in
                let shown = Self.display(item)
                row(shown.name, shown.value, color: Theme.muted)
            }
        }
    }

    @ViewBuilder
    private var readinessSection: some View {
        if !readiness.isEmpty {
            SectionHeader("Emissions readiness · \(readiness.filter(\.isReady).count) of \(readiness.count) ready")
            Panel {
                VStack(spacing: 0) {
                    ForEach(readiness) { monitor in
                        row(monitor.name, monitor.isReady ? "Ready" : "Not ready",
                            color: monitor.isReady ? Theme.statusOK : Theme.statusSoon)
                    }
                }
            }
        }
    }

    private func row(_ name: String, _ value: String, color: Color) -> some View {
        HStack {
            Text(name).foregroundStyle(Theme.foreground)
            Spacer()
            Text(value).foregroundStyle(color).monospacedDigit()
        }
        .font(.subheadline)
        .frame(minHeight: 34)
        .accessibilityElement(children: .combine)
    }

    /// In the units the rest of the app shows.
    private static func display(_ item: FreezeFrame.Value) -> (name: String, value: String) {
        func whole(_ number: Double) -> String { Int(number.rounded()).formatted() }
        return switch item.pid {
        case .speed: ("Speed", "\(whole(item.value * 0.621371)) mph")
        case .rpm: ("Engine speed", "\(whole(item.value)) RPM")
        case .coolantTemperature: ("Coolant", "\(whole(item.value * 9 / 5 + 32)) °F")
        case .engineLoad: ("Engine load", "\(whole(item.value))%")
        default: ("PID \(item.pid.rawValue)", whole(item.value))
        }
    }

    private func load() async {
        do {
            let codes = try await obd.source.readTroubleCodes()
            phase = .loaded(codes.map(TroubleCodes.info(for:)))
            obd.noteTroubleCodes(codes)
            // Saving the history happens in OBDSession.onCodes.
            // Extras: if the car won't answer these, the codes still show.
            freezeFrame = codes.isEmpty ? nil : try? await obd.source.readFreezeFrame()
            readiness = (try? await obd.source.readReadiness()) ?? []
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func clear() async {
        isClearing = true
        defer { isClearing = false }
        do {
            try await obd.source.clearTroubleCodes()
            if let vehicle = trips.vehicle {
                try? await store.backend.markTroubleCodesCleared(vehicleID: vehicle.id)
            }
            await load()
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
