import Foundation

/// One saved sample of a value during a trip.
public struct TripSample: Codable, Hashable, Sendable {
    /// `OBDPID.rawValue`; stored as a plain number so old trips keep decoding if PIDs are added later.
    public let pid: Int
    public let value: Double
    public let recordedAt: Date

    public init(pid: Int, value: Double, recordedAt: Date) {
        self.pid = pid; self.value = value; self.recordedAt = recordedAt
    }
}

/// A finished drive: summary numbers plus the downsampled readings.
public struct RecordedTrip: Codable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let vehicleID: UUID
    public let startedAt: Date
    public let endedAt: Date
    public let distanceMiles: Double
    /// Distance over the time spent moving, not counting stops.
    public let avgSpeedMph: Double?
    public let maxSpeedMph: Double?
    public let maxRPM: Double?
    public let maxCoolantC: Double?
    /// How far the fuel gauge dropped, in points of a full tank. Nil if unknown or the tank was filled mid-trip.
    public let fuelUsedPercent: Double?
    /// Fuel burned, worked out from the car's fuel rate (or air flow). Nil if the car reports neither.
    public let fuelUsedGallons: Double?
    public let distanceSource: String
    public let samples: [TripSample]

    public init(
        id: UUID, vehicleID: UUID, startedAt: Date, endedAt: Date, distanceMiles: Double,
        avgSpeedMph: Double?, maxSpeedMph: Double?, maxRPM: Double?, maxCoolantC: Double?,
        fuelUsedPercent: Double?, fuelUsedGallons: Double? = nil, distanceSource: String = "obd", samples: [TripSample]
    ) {
        self.id = id; self.vehicleID = vehicleID; self.startedAt = startedAt; self.endedAt = endedAt
        self.distanceMiles = distanceMiles; self.avgSpeedMph = avgSpeedMph; self.maxSpeedMph = maxSpeedMph
        self.maxRPM = maxRPM; self.maxCoolantC = maxCoolantC; self.fuelUsedPercent = fuelUsedPercent
        self.fuelUsedGallons = fuelUsedGallons; self.distanceSource = distanceSource; self.samples = samples
    }

    public var duration: TimeInterval { endedAt.timeIntervalSince(startedAt) }

    /// Miles per gallon over the trip. Nil without fuel data or for a trip too short to say.
    public var mpg: Double? {
        guard let gallons = fuelUsedGallons, gallons >= 0.01, distanceMiles >= 0.5 else { return nil }
        return distanceMiles / gallons
    }
}

public let kilometersPerMile = 1.609344

/// Watches the stream of OBD readings and cuts it into trips. Pure logic: it
/// only reads the timestamps on the readings, so tests can replay any drive.
///
/// A trip starts when the vehicle starts moving and ends once it has been
/// stopped for `endAfterStopped` seconds (or when `finish` is called). Distance
/// is the integral of vehicle speed, with gaps in the data not counted as driving.
/// Speed normally comes from the car; readings marked `fromGPS` stand in when the
/// car doesn't report speed, and the trip records which source its distance came from.
public struct TripRecorder: Sendable {
    public struct Settings: Sendable {
        /// Speed that counts as "moving", in km/h.
        public var movingKmh = 5.0
        /// Speed below which the vehicle counts as stopped, in km/h.
        public var stoppedKmh = 1.0
        /// A stop this long ends the trip.
        public var endAfterStopped: TimeInterval = 180
        /// Stopped with the engine reading 0 RPM this long ends the trip.
        /// (An RPM request the car answers with "NO DATA", as in accessory mode, counts as 0 RPM.)
        public var engineOffAfter: TimeInterval = 3
        /// One saved sample of each value per this many seconds.
        public var sampleInterval: TimeInterval = 15
        /// Gaps in the speed data longer than this aren't counted as driving.
        public var maxGap: TimeInterval = 5
        /// Trips shorter than this are dropped as noise (a car moved in a parking lot).
        public var minDistanceMiles = 0.1

        public init() {}
    }

    public struct Progress: Sendable, Equatable {
        public var startedAt: Date
        public var distanceMiles: Double
        public var lastUpdate: Date
    }

    public let settings: Settings
    public let vehicleID: UUID

    fileprivate struct SpeedPoint: Codable, Sendable {
        var kmh: Double
        var at: Date
    }

    fileprivate struct RatePoint: Codable, Sendable {
        var litersPerHour: Double
        var at: Date
    }

    fileprivate struct Active: Codable, Sendable {
        /// Set when the trip starts, so finishing a restored copy twice can't make two trips.
        var id = UUID()
        var startedAt: Date
        var lastMovingAt: Date
        var distanceKm = 0.0
        /// The part of `distanceKm` that came from GPS speed.
        var gpsKm = 0.0
        var movingSeconds = 0.0
        var lastSpeed: SpeedPoint?
        var stoppedSince: Date?
        /// Since when the engine has read 0 RPM. Nil while it is running or unknown.
        var rpmZeroSince: Date?
        var maxSpeedKmh = 0.0
        var maxRPM: Double?
        var maxCoolant: Double?
        var firstFuel: Double?
        var lastFuel: Double?
        /// Fuel burned, in litres, from the car's fuel rate and, as a fallback, from air flow.
        var fuelRateLiters: Double?
        var lastFuelRate: RatePoint?
        var airFlowLiters: Double?
        var lastAirFlowRate: RatePoint?
        var lastSampleAt: [OBDPID: Date] = [:]
        var samples: [TripSample] = []
        var lastUpdate: Date
    }

    /// A trip in progress, in a form that can be written to disk and picked up again.
    public struct Snapshot: Codable, Sendable {
        public let vehicleID: UUID
        fileprivate let active: Active
        public var tripID: UUID { active.id }
    }

    private var active: Active?
    private var lastSeenSpeed: (kmh: Double, at: Date)?

    public init(vehicleID: UUID, settings: Settings = Settings()) {
        self.vehicleID = vehicleID
        self.settings = settings
    }

    /// Picks a saved trip back up, for when the app was closed partway through a drive.
    public init(snapshot: Snapshot, settings: Settings = Settings()) {
        self.init(vehicleID: snapshot.vehicleID, settings: settings)
        active = snapshot.active
    }

    /// Nil when no trip is in progress.
    public var snapshot: Snapshot? {
        active.map { Snapshot(vehicleID: vehicleID, active: $0) }
    }

    /// Nil when no trip is in progress.
    public var progress: Progress? {
        active.map { Progress(startedAt: $0.startedAt, distanceMiles: $0.distanceKm / kilometersPerMile, lastUpdate: $0.lastUpdate) }
    }

    public var isRecording: Bool { active != nil }

    /// Feeds one batch of readings in. Returns a finished trip when this batch ended one.
    public mutating func ingest(_ readings: [OBDReading], fromGPS: Bool = false) -> RecordedTrip? {
        var finished: RecordedTrip?
        for reading in readings.sorted(by: { $0.timestamp < $1.timestamp }) {
            if let trip = ingest(reading, fromGPS: fromGPS) { finished = trip }
        }
        return finished
    }

    /// Ends the trip in progress now (the user tapped End, or the adapter disconnected).
    /// Returns nil if nothing was recording or the trip was too short to keep.
    public mutating func finish() -> RecordedTrip? {
        guard let current = active else { return nil }
        active = nil
        lastSeenSpeed = nil
        return build(current, endedAt: current.lastMovingAt)
    }

    /// Ends the trip if no speed has arrived for `endAfterStopped`: the car went quiet
    /// (switched off, or in accessory mode), or the app was closed. Call it now and then,
    /// because silence sends no readings. Returns nil if the trip goes on, or was too short
    /// to keep (`isRecording` tells those apart).
    public mutating func finishIfIdle(now: Date) -> RecordedTrip? {
        guard let last = active?.lastSpeed, now.timeIntervalSince(last.at) >= settings.endAfterStopped else { return nil }
        return finish()
    }

    /// Whether the engine has been switched off (0 RPM for `engineOffAfter`), which ends a trip
    /// sooner than the three-minute rule. Only ever true while stopped. Ask only while connected.
    public func engineOff(now: Date) -> Bool {
        guard let current = active, let speed = current.lastSpeed, speed.kmh < settings.movingKmh,
              let since = current.rpmZeroSince else { return false }
        return now.timeIntervalSince(since) >= settings.engineOffAfter
    }

    private mutating func ingest(_ reading: OBDReading, fromGPS: Bool) -> RecordedTrip? {
        if reading.pid == .speed { return ingestSpeed(reading, fromGPS: fromGPS) }
        guard var current = active else { return nil }
        record(reading, into: &current)
        current.lastUpdate = max(current.lastUpdate, reading.timestamp)
        active = current
        return nil
    }

    private mutating func ingestSpeed(_ reading: OBDReading, fromGPS: Bool) -> RecordedTrip? {
        let kmh = reading.value
        let now = reading.timestamp
        // Speed returning after a long silence belongs to a new drive, not the old one.
        if let last = active?.lastSpeed, now.timeIntervalSince(last.at) >= settings.endAfterStopped {
            let previous = finish()
            _ = ingestSpeed(reading, fromGPS: fromGPS)
            return previous
        }
        defer { lastSeenSpeed = (kmh, now) }

        guard var current = active else {
            // Idle: start a trip on the first moving reading.
            guard kmh >= settings.movingKmh else { return nil }
            var started = Active(startedAt: now, lastMovingAt: now, lastUpdate: now)
            // Count the stretch from the previous (slower) reading, so the trip's first seconds aren't lost.
            if let previous = lastSeenSpeed, now.timeIntervalSince(previous.at) <= settings.maxGap {
                started.startedAt = previous.at
                accumulate(&started, from: previous, to: (kmh, now), fromGPS: fromGPS)
            }
            record(reading, into: &started)
            started.lastSpeed = SpeedPoint(kmh: kmh, at: now)
            active = started
            return nil
        }

        if let previous = current.lastSpeed {
            accumulate(&current, from: (previous.kmh, previous.at), to: (kmh, now), fromGPS: fromGPS)
        }
        current.lastSpeed = SpeedPoint(kmh: kmh, at: now)
        current.lastUpdate = max(current.lastUpdate, now)
        record(reading, into: &current)

        if kmh >= settings.stoppedKmh {
            current.stoppedSince = nil
            current.lastMovingAt = now
        } else if current.stoppedSince == nil {
            current.stoppedSince = now
        }

        if let since = current.stoppedSince, now.timeIntervalSince(since) >= settings.endAfterStopped {
            active = nil
            lastSeenSpeed = nil
            return build(current, endedAt: current.lastMovingAt)
        }
        active = current
        return nil
    }

    /// Adds the distance and moving time between two speed readings (trapezoid rule).
    private func accumulate(_ trip: inout Active, from previous: (kmh: Double, at: Date), to next: (kmh: Double, at: Date), fromGPS: Bool) {
        let dt = next.at.timeIntervalSince(previous.at)
        guard dt > 0, dt <= settings.maxGap else { return }
        let km = (previous.kmh + next.kmh) / 2 * dt / 3600
        trip.distanceKm += km
        if fromGPS { trip.gpsKm += km }
        if max(previous.kmh, next.kmh) >= settings.stoppedKmh { trip.movingSeconds += dt }
    }

    private func record(_ reading: OBDReading, into trip: inout Active) {
        switch reading.pid {
        case .speed: trip.maxSpeedKmh = max(trip.maxSpeedKmh, reading.value)
        case .rpm:
            trip.maxRPM = max(trip.maxRPM ?? reading.value, reading.value)
            trip.rpmZeroSince = reading.value > 0 ? nil : (trip.rpmZeroSince ?? reading.timestamp)
        case .coolantTemperature: trip.maxCoolant = max(trip.maxCoolant ?? reading.value, reading.value)
        case .fuelLevel:
            if trip.firstFuel == nil { trip.firstFuel = reading.value }
            trip.lastFuel = reading.value
        case .fuelRate:
            Self.integrate(reading.value, at: reading.timestamp, total: &trip.fuelRateLiters, last: &trip.lastFuelRate)
        case .massAirFlow:
            // Petrol burns at about 14.7 g of air per g of fuel, and a litre weighs about 745 g.
            Self.integrate(reading.value * 3600 / 14.7 / 745, at: reading.timestamp, total: &trip.airFlowLiters, last: &trip.lastAirFlowRate)
        default: break
        }

        let due = trip.lastSampleAt[reading.pid].map { reading.timestamp.timeIntervalSince($0) >= settings.sampleInterval } ?? true
        if due {
            trip.lastSampleAt[reading.pid] = reading.timestamp
            trip.samples.append(TripSample(pid: Int(reading.pid.rawValue), value: reading.value, recordedAt: reading.timestamp))
        }
    }

    /// Adds litres burned between two rate readings (trapezoid rule). Gaps over 15 s aren't counted.
    private static func integrate(_ litersPerHour: Double, at time: Date, total: inout Double?, last: inout RatePoint?) {
        if let previous = last {
            let dt = time.timeIntervalSince(previous.at)
            if dt > 0, dt <= 15 { total = (total ?? 0) + (previous.litersPerHour + litersPerHour) / 2 * dt / 3600 }
        }
        last = RatePoint(litersPerHour: litersPerHour, at: time)
    }

    /// "obd" when the car supplied all the distance, "gps" when GPS did, "mixed" for both.
    static func source(gpsKm: Double, totalKm: Double) -> String {
        if gpsKm <= 0 { return "obd" }
        return gpsKm >= totalKm - 1e-9 ? "gps" : "mixed"
    }

    private func build(_ trip: Active, endedAt: Date) -> RecordedTrip? {
        let miles = trip.distanceKm / kilometersPerMile
        guard miles >= settings.minDistanceMiles else { return nil }

        let avgSpeed = trip.movingSeconds > 0 ? miles / (trip.movingSeconds / 3600) : nil
        var fuelUsed: Double?
        if let first = trip.firstFuel, let last = trip.lastFuel, last <= first {
            fuelUsed = first - last
        }
        let liters = trip.fuelRateLiters ?? trip.airFlowLiters
        let gallons = liters.flatMap { $0 > 0 ? $0 * 0.264172 : nil }
        return RecordedTrip(
            id: trip.id, vehicleID: vehicleID, startedAt: trip.startedAt, endedAt: max(endedAt, trip.startedAt),
            distanceMiles: miles, avgSpeedMph: avgSpeed, maxSpeedMph: trip.maxSpeedKmh / kilometersPerMile,
            maxRPM: trip.maxRPM, maxCoolantC: trip.maxCoolant, fuelUsedPercent: fuelUsed,
            fuelUsedGallons: gallons, distanceSource: Self.source(gpsKm: trip.gpsKm, totalKm: trip.distanceKm),
            samples: trip.samples
        )
    }
}
