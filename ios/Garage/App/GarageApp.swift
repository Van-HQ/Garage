import SwiftUI
import GarageCore

@main
struct GarageApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let services = AppServices.shared

    var body: some Scene {
        WindowGroup {
            Group {
                if let services {
                    RootView()
                        .environment(services.auth)
                        .environment(services.store)
                        .environment(services.obd)
                        .environment(services.trips)
                } else {
                    MissingConfigView()
                }
            }
            .tint(Theme.accent)
            .appliesAppearance()
        }
    }
}

/// The long-lived objects the app runs on, built once at launch.
@MainActor
struct AppServices {
    let auth: AuthModel
    let store: GarageStore
    /// Live vehicle data from the Bluetooth adapter.
    let obd: OBDSession
    let trips: TripController

    init(auth: AuthModel, store: GarageStore) {
        self.auth = auth
        self.store = store
        // The old "Simulated drive" switch is gone; forget what it was set to.
        UserDefaults.standard.removeObject(forKey: "obd.useSimulator")
        let obd = OBDSession(source: Self.makeSource(simulated: Self.wantsSimulator))
        self.obd = obd
        let trips = TripController(obd: obd, store: store)
        self.trips = trips
        // Each trouble-code read is saved, so the Care screen and CarPlay can show open codes without the adapter.
        obd.onCodes = { [weak store, weak trips] codes in
            guard let store, let vehicle = trips?.vehicle else { return }
            Task {
                try? await store.backend.reconcileTroubleCodes(vehicleID: vehicle.id, codes: codes)
                await store.refreshOpenCodes()
            }
        }
    }

    /// The debug-only demo mode, which uses a fake backend, so nothing real can be polluted.
    static var isDemo: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-demo")
        #else
        return false
        #endif
    }

    /// Only `-demo` simulates; everything else reads the real adapter.
    static var wantsSimulator: Bool { isDemo }

    static func makeSource(simulated: Bool) -> OBDDataSource {
        simulated
            ? SimulatedOBDSource()
            : ELM327Source(displayName: "Bluetooth adapter") { try await BLEAdapterTransport.open() }
    }

    /// One shared set, so the phone and CarPlay scenes use the same data and OBD session.
    static let shared: AppServices? = make()

    /// Nil when the Supabase settings are missing from the build.
    static func make() -> AppServices? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            return AppServices(auth: AuthModel(service: DemoAuthService()), store: GarageStore(backend: DemoBackend()))
        }
        #endif
        guard let config = AppConfig.load() else { return nil }
        let client = makeSupabaseClient(config: config)
        return AppServices(auth: AuthModel(service: SupabaseAuthService(client: client)), store: GarageStore(backend: SupabaseBackend(client: client)))
    }
}
