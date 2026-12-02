import Foundation
import GarageCore
import Observation

/// Turns the live OBD stream into saved trips: records them as they happen,
/// queues each finished trip on disk, and uploads the queue whenever it can.
@MainActor
@Observable
final class TripController {
    /// The trip being recorded right now, if any.
    private(set) var progress: TripRecorder.Progress?
    /// Finished trips not yet uploaded.
    private(set) var pending: [PendingTrip] = []
    private(set) var isSyncing = false
    /// Why the last upload attempt failed, in plain words. Nil when the last attempt worked.
    private(set) var syncProblem: String?

    private let obd: OBDSession
    private let store: GarageStore
    private let queue: TripQueue
    private var recorder: TripRecorder?
    private let location = LocationSpeedSource()
    private let activeFile = ActiveTripFile()
    private var lastActiveSave: (tripID: UUID, at: Date)?
    /// How often the trip in progress is written to disk.
    private static let activeSaveInterval: TimeInterval = 15
    /// When the car last gave a speed reading. GPS speed is only used once this goes stale.
    private var lastCarSpeedAt: Date?
    /// Set while a trip is being held open after the adapter dropped, waiting for it to come back.
    private var heldSince: Date?
    /// While held, only GPS speed this fast counts, so walking away from the car doesn't extend the trip.
    private static let heldDrivingKmh = 15.0
    /// How long the car can stay silent on speed before GPS fills in.
    private static let carSpeedStaleAfter: TimeInterval = 5
    private static let vehicleKey = "drive.vehicleID"
    private static let wipedSimulatedKey = "trips.wipedSimulated.v1"

    /// The vehicle being driven. Defaults to the first one; remembered between launches.
    var vehicleID: UUID? {
        didSet { UserDefaults.standard.set(vehicleID?.uuidString, forKey: Self.vehicleKey) }
    }

    init(obd: OBDSession, store: GarageStore, queue: TripQueue = TripQueue()) {
        self.obd = obd
        self.store = store
        self.queue = queue
        self.vehicleID = UserDefaults.standard.string(forKey: Self.vehicleKey).flatMap(UUID.init(uuidString:))

        // A trip the app was closed in the middle of. It carries on if the drive does;
        // otherwise `closeIdleTrip` saves it once the vehicles have loaded.
        if let saved = activeFile.load() {
            recorder = TripRecorder(snapshot: saved)
            progress = recorder?.progress
            self.vehicleID = saved.vehicleID
        }

        obd.onReadings = { [weak self] readings in self?.handle(readings) }
        obd.onConnect = { [weak self] in self?.adapterConnected() }
        obd.onDisconnect = { [weak self] byUser in self?.adapterEnded(byUser: byUser) }
        location.onSpeed = { [weak self] reading in self?.handleGPS(reading) }
        Task { [weak self] in
            guard let self else { return }
            // One-time clean-out: any trips queued before now came from the simulated drive.
            if !UserDefaults.standard.bool(forKey: Self.wipedSimulatedKey) {
                await self.queue.clear()
                UserDefaults.standard.set(true, forKey: Self.wipedSimulatedKey)
            }
            self.pending = await self.queue.all()
        }
        // A switched-off car sends nothing, so check on a clock whether the trip is over.
        Task { [weak self] in
            var beat = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard let self else { return }
                self.closeIdleTrip()
                beat += 1
                if beat % 3 == 0, self.heldSince != nil { self.obd.autoConnect() }
            }
        }
    }

    var vehicle: Vehicle? {
        store.vehicles.first { $0.id == vehicleID } ?? store.vehicles.first
    }

    var isRecording: Bool { progress != nil }

    // MARK: The adapter coming and going

    private func adapterConnected() {
        location.start()
        if heldSince != nil, recorder?.snapshot != nil { DiagnosticsLog.shared.note("adapter back; trip continues") }
        heldSince = nil
    }

    /// Stop ends the trip. A dropped adapter holds it: GPS keeps running (which also keeps the app
    /// awake to reconnect), and the three-minute rule ends it if the drive doesn't carry on.
    private func adapterEnded(byUser: Bool) {
        lastCarSpeedAt = nil
        if !byUser, recorder?.snapshot != nil {
            heldSince = Date()
            DiagnosticsLog.shared.note("adapter dropped during a trip; holding it for a reconnect")
            saveActiveTrip(force: true)
            return
        }
        heldSince = nil
        location.stop()
        finishCurrentTrip()
    }

    // MARK: Recording

    private func handle(_ readings: [OBDReading]) {
        if let speed = readings.last(where: { $0.pid == .speed }) { lastCarSpeedAt = speed.timestamp }
        ingest(readings, fromGPS: false)
    }

    /// GPS speed counts only when the car isn't reporting its own, so the two never double-count.
    private func handleGPS(_ reading: OBDReading) {
        if let last = lastCarSpeedAt, reading.timestamp.timeIntervalSince(last) < Self.carSpeedStaleAfter { return }
        if heldSince != nil, reading.value < Self.heldDrivingKmh { return }
        ingest([reading], fromGPS: true)
    }

    private func ingest(_ readings: [OBDReading], fromGPS: Bool) {
        guard let vehicle else { return }
        // A made-up drive must never become a saved trip or add miles to a real odometer.
        if obd.source is SimulatedOBDSource, !AppServices.isDemo { return }
        if recorder?.vehicleID != vehicle.id {
            // Only reachable between trips: the picker is locked while one is recording.
            recorder = TripRecorder(vehicleID: vehicle.id)
        }
        let before = recorder?.snapshot?.tripID
        let finished = recorder?.ingest(readings, fromGPS: fromGPS)
        if finished != nil { DiagnosticsLog.shared.note("closing trip: stopped for 3 minutes, or speed came back after a long gap") }
        settle(finished, previousTripID: before)
        saveActiveTrip()
    }

    /// Ends the trip if the car has been silent too long. Safe to call any time.
    func closeIdleTrip(now: Date = Date()) {
        // Saving needs the vehicle's odometer, so wait until the vehicles have loaded.
        guard store.hasLoaded, let tripID = recorder?.snapshot?.tripID else { return }
        guard store.vehicles.contains(where: { $0.id == recorder?.vehicleID }) else {
            // The vehicle was deleted: there is nothing to save this trip against.
            recorder = nil
            settle(nil, previousTripID: tripID)
            return
        }
        if case .connected = obd.state, let off = recorder?.engineOff(now: now, carSilentFor: obd.dataAge) {
            DiagnosticsLog.shared.note("closing trip: engine off (\(off == .rpmZero ? "RPM 0" : "car stopped answering"))")
            settle(recorder?.finish(), previousTripID: tripID)
            return
        }
        let finished = recorder?.finishIfIdle(now: now)
        if finished != nil { DiagnosticsLog.shared.note("closing trip: no speed reading for 3 minutes") }
        settle(finished, previousTripID: tripID)
    }

    /// Writes the trip in progress to disk, at most every few seconds unless forced.
    func saveActiveTrip(force: Bool = false) {
        guard let snapshot = recorder?.snapshot else { return }
        let now = Date()
        if !force, let last = lastActiveSave, last.tripID == snapshot.tripID,
           now.timeIntervalSince(last.at) < Self.activeSaveInterval { return }
        activeFile.save(snapshot)
        lastActiveSave = (snapshot.tripID, now)
    }

    /// Updates the screen after the recorder changed, and queues a trip that just finished.
    private func settle(_ finished: RecordedTrip?, previousTripID: UUID?) {
        progress = recorder?.progress
        // The held trip is over, so stop waiting for the adapter and stop GPS.
        if heldSince != nil, finished != nil || recorder?.snapshot == nil {
            heldSince = nil
            location.stop()
        }
        if let finished {
            let miles = finished.distanceMiles.formatted(.number.precision(.fractionLength(1)))
            DiagnosticsLog.shared.note("trip saved: \(miles) mi, last moving \(finished.endedAt.formatted(date: .omitted, time: .standard))")
            // Its saved copy is deleted once it is safely in the upload queue.
            enqueue(finished)
        } else if let previousTripID, recorder?.snapshot?.tripID != previousTripID {
            activeFile.remove(tripID: previousTripID) // too short to keep
        }
    }

    /// Throws away trips that haven't uploaded yet.
    func discardPending() {
        pending = []
        Task { await queue.clear() }
    }

    /// A vehicle was deleted: drop anything still on its way to it.
    func forget(vehicleID id: UUID) async {
        if recorder?.vehicleID == id {
            let tripID = recorder?.snapshot?.tripID
            recorder = nil
            settle(nil, previousTripID: tripID)
        }
        if vehicleID == id { vehicleID = nil }
        await queue.remove(vehicleID: id)
        pending = await queue.all()
    }

    /// The user tapped End or Stop.
    func finishCurrentTrip() {
        let before = recorder?.snapshot?.tripID
        let finished = recorder?.finish()
        if finished != nil { DiagnosticsLog.shared.note("closing trip: stopped or End trip tapped") }
        settle(finished, previousTripID: before)
    }

    private func enqueue(_ trip: RecordedTrip) {
        // The odometer after this trip: the latest known reading plus the trip, or
        // the latest pending trip's reading if that is higher (several trips can
        // queue up offline, and each must build on the one before).
        let known = store.vehicles.first { $0.id == trip.vehicleID }?.currentMileage
        let queued = pending.filter { $0.trip.vehicleID == trip.vehicleID }.compactMap(\.odometerAfter).max()
        let base = [known, queued].compactMap { $0 }.max()
        let item = PendingTrip(trip: trip, odometerAfter: base.map { $0 + Int(trip.distanceMiles.rounded()) })

        let name = store.vehicles.first { $0.id == trip.vehicleID }?.name ?? "Trip"
        CarPlayMemory.saveSummary(TripSummary(trip: trip, vehicleName: name))

        pending.append(item)
        Task {
            await queue.add(item)
            activeFile.remove(tripID: item.trip.id)
            await syncPending()
        }
    }

    // MARK: Uploading

    /// Uploads whatever is waiting. Safe to call any time, including while already uploading.
    func syncPending() async {
        guard !isSyncing else { return }
        pending = await queue.all()
        guard !pending.isEmpty else { return }

        isSyncing = true
        defer { isSyncing = false }

        var uploadedAny = false
        for var item in pending {
            do {
                try await upload(&item)
                await queue.remove(id: item.id)
                uploadedAny = true
                syncProblem = nil
            } catch {
                item.lastError = error.localizedDescription
                await queue.update(item)
                syncProblem = Self.friendly(error)
                break
            }
        }
        pending = await queue.all()
        if uploadedAny { await store.refresh() }
    }

    private func upload(_ item: inout PendingTrip) async throws {
        let backend = store.backend
        let trip = item.trip

        if !item.tripSaved {
            try await backend.saveTrip(trip)
            item.tripSaved = true
            await queue.update(item)
        }

        let chunkSize = 500
        while item.samplesSaved < trip.samples.count {
            let end = min(item.samplesSaved + chunkSize, trip.samples.count)
            try await backend.saveTripReadings(Array(trip.samples[item.samplesSaved..<end]), for: trip)
            item.samplesSaved = end
            await queue.update(item)
        }

        if let odometer = item.odometerAfter, !item.mileageLogged {
            let miles = trip.distanceMiles.formatted(.number.precision(.fractionLength(1)))
            try await backend.logTripMileage(
                id: item.mileageLogID, vehicleID: trip.vehicleID, mileage: odometer,
                note: "Trip: \(miles) mi (\(trip.distanceSource == "obd" ? "OBD" : trip.distanceSource == "gps" ? "GPS" : "OBD + GPS"))", recordedAt: trip.endedAt
            )
            item.mileageLogged = true
            await queue.update(item)
        }
    }

    /// A missing table is the one failure with a known fix, so say so.
    static func friendly(_ error: Error) -> String {
        let text = error.localizedDescription
        if text.contains("schema cache") || text.contains("does not exist") {
            return "The trip tables aren't set up in Supabase yet. Run the OBD section of supabase/schema.sql, then retry."
        }
        return text
    }
}
