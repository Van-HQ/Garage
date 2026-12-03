import Foundation
import GarageCore
import Observation

/// Holds the live connection to an OBD source and the newest value of each PID.
/// The gauge screen reads this; trip logging and CarPlay will read it too.
@MainActor
@Observable
final class OBDSession {
    private(set) var state: OBDConnectionState = .disconnected
    private(set) var latest: [OBDPID: OBDReading] = [:]
    /// Averages the sloshing fuel level over the last two minutes.
    private var fuelSmoother = FuelLevelSmoother()

    let source: OBDDataSource
    private var task: Task<Void, Never>?

    /// Stored trouble codes from the latest read, such as ["P0456"].
    private(set) var troubleCodes: [String] = []
    /// False until the first read after connecting, so screens can tell "no codes" from "not read yet".
    private(set) var hasReadCodes = false
    /// Problems happening right now: hot coolant, or a trouble code the car is reporting.
    /// An alert leaves this list when its cause goes away. CarPlay shows each one once.
    private(set) var alerts: [DriveAlert] = []

    private var coolantHot = false
    private var codeTask: Task<Void, Never>?
    /// How often the connected car is asked for trouble codes.
    private static let codeInterval: Duration = .seconds(60)

    /// Called with every batch of readings, as they arrive. Trip recording listens here.
    var onReadings: (([OBDReading]) -> Void)?
    /// Called with each trouble-code read, so the app can save it.
    var onCodes: (@MainActor ([String]) -> Void)?
    /// Called when the adapter connects and starts delivering readings.
    var onConnect: (() -> Void)?
    /// Called when the connection ends. True when the user stopped it; false when it dropped or failed.
    var onDisconnect: ((_ byUser: Bool) -> Void)?

    init(source: OBDDataSource) {
        self.source = source
    }

    var isActive: Bool { task != nil }

    // MARK: Connecting

    /// Set by Stop, so Garage doesn't reconnect behind the driver's back.
    private var stoppedByUser = false
    /// True once the current attempt has reached the car.
    private var hasConnected = false

    /// Connects without being asked: when the app opens, and while CarPlay is up.
    /// Real adapters only (and the made-up drive in `-demo`). A failed try stays quiet.
    func autoConnect() {
        guard !stoppedByUser, !(source is SimulatedOBDSource) || AppServices.isDemo else { return }
        start(automatic: true)
    }

    /// Opening the app or plugging into CarPlay again lets automatic connecting resume.
    func allowAutoConnect() {
        stoppedByUser = false
    }

    func start(automatic: Bool = false) {
        guard task == nil else { return }
        if !automatic { stoppedByUser = false }
        hasConnected = false
        task = Task { [weak self, source] in
            for await event in source.events() {
                guard let self, !Task.isCancelled else { break }
                switch event {
                case .state(let state):
                    // Not being near the truck is normal, so an automatic try just ends as "Not connected".
                    if case .failed = state, automatic, !self.hasConnected {
                        self.state = .disconnected
                    } else {
                        self.state = state
                    }
                    switch state {
                    case .connected:
                        DiagnosticsLog.shared.adapterConnected()
                        self.hasConnected = true
                        self.startCodePolling()
                        self.logSupportedPIDs()
                        self.onConnect?()
                    case .disconnected, .failed:
                        if case .failed = state {
                            DiagnosticsLog.shared.adapterEnded("lost the connection")
                        } else {
                            DiagnosticsLog.shared.adapterEnded("disconnected")
                        }
                        self.stopCodePolling()
                        // A try that never connected must not end a trip waiting to carry on.
                        if self.hasConnected { self.onDisconnect?(false) }
                    default: break
                    }
                case .readings(let raw):
                    DiagnosticsLog.shared.readingArrived()
                    let readings = raw.map { reading in
                        guard reading.pid == .fuelLevel else { return reading }
                        let level = self.fuelSmoother.add(reading.value, at: reading.timestamp)
                        return OBDReading(pid: .fuelLevel, value: level, timestamp: reading.timestamp)
                    }
                    for reading in readings { self.latest[reading.pid] = reading }
                    self.checkCoolant(in: readings)
                    self.onReadings?(readings)
                }
            }
            // The stream ended by itself: free the slot so the next connect can run.
            guard !Task.isCancelled else { return }
            self?.task = nil
            self?.latest = [:]
        }
    }

    func stop() {
        DiagnosticsLog.shared.adapterEnded("stopped by you")
        stoppedByUser = true
        // Even between retries: Stop also ends a trip being held for a reconnect.
        onDisconnect?(true)
        hasConnected = false
        stopCodePolling()
        task?.cancel()
        task = nil
        state = .disconnected
        latest = [:]
    }

    func value(_ pid: OBDPID) -> Double? { latest[pid]?.value }

    /// Seconds since the car last answered with anything, or nil before its first answer.
    var dataAge: TimeInterval? {
        latest.values.map(\.timestamp).max().map { Date().timeIntervalSince($0) }
    }

    /// Notes which readings the car says it has, so an empty gauge can be explained from the log.
    private func logSupportedPIDs() {
        Task { [source] in
            guard let pids = try? await source.readSupportedPIDs(), !pids.isEmpty else { return }
            DiagnosticsLog.shared.note("truck supports PIDs: " + pids.map { String(format: "%02X", $0) }.joined(separator: " "))
        }
    }

    // MARK: Alerts and trouble codes

    /// Records a fresh trouble-code read, from the background poll or from the codes screen.
    func noteTroubleCodes(_ codes: [String]) {
        let previous = Set(troubleCodes)
        troubleCodes = codes
        hasReadCodes = true
        onCodes?(codes)
        // Alerts for codes the car no longer reports go away; new codes add one.
        alerts.removeAll { $0.kind == .checkEngine && !codes.contains(String($0.id.dropFirst("code-".count))) }
        for alert in DriveAlerts.newCodes(previous: previous, current: codes) where !alerts.contains(alert) {
            alerts.append(alert)
        }
    }

    private func checkCoolant(in readings: [OBDReading]) {
        guard let reading = readings.last(where: { $0.pid == .coolantTemperature }) else { return }
        let result = DriveAlerts.coolant(celsius: reading.value, wasHot: coolantHot)
        coolantHot = result.isHot
        if let alert = result.alert, !alerts.contains(alert) { alerts.append(alert) }
        if !result.isHot { alerts.removeAll { $0.kind == .coolantHot } }
    }

    /// Asks the car for trouble codes now and then while connected, so a new check-engine
    /// light is noticed without anyone opening the codes screen.
    private func startCodePolling() {
        guard codeTask == nil else { return }
        codeTask = Task { [weak self, source] in
            while !Task.isCancelled {
                if let codes = try? await source.readTroubleCodes() {
                    guard let self, !Task.isCancelled else { return }
                    self.noteTroubleCodes(codes)
                }
                try? await Task.sleep(for: Self.codeInterval)
            }
        }
    }

    private func stopCodePolling() {
        codeTask?.cancel()
        codeTask = nil
        troubleCodes = []
        hasReadCodes = false
        alerts = []
        coolantHot = false
    }
}
