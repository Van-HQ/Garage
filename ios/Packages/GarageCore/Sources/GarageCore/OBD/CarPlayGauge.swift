import Foundation

/// What one CarPlay dial shows. The rules live here so they can be tested; the app only draws them.
public struct CarPlayGauge: Equatable, Sendable {
    public enum Kind: CaseIterable, Sendable {
        case coolant, oil, boost, manifold, barometric, airflow, fuelRate, battery
        case throttle, load, intake, fuel, mpg, shortTrim, longTrim, tripMiles, tripTime
    }

    /// The two gauge screens. CarPlay's grid takes eight at most, which a wide screen shows as
    /// two rows of four. Speed and RPM are left out: the truck's own dash has them.
    public enum Screen: CaseIterable, Sendable {
        case engine, drive

        public var title: String { self == .engine ? "Engine" : "Drive" }

        public var kinds: [Kind] {
            switch self {
            case .engine: [.coolant, .oil, .boost, .manifold, .barometric, .airflow, .fuelRate, .battery]
            case .drive: [.throttle, .load, .intake, .mpg, .shortTrim, .longTrim, .tripMiles, .tripTime]
            }
        }
    }

    /// The number a dial is drawn from, in OBD units (kPa for boost, miles and seconds for the trip).
    /// Nil if the car hasn't answered, or, for the trip, nothing is being recorded.
    public static func raw(_ kind: Kind, reading: (OBDPID) -> Double?,
                           trip: (miles: Double, seconds: TimeInterval)?) -> Double? {
        switch kind {
        case .coolant: reading(.coolantTemperature)
        case .oil: reading(.engineOilTemperature)
        case .boost:
            // Pressure above the air outside. Negative is vacuum.
            if let manifold = OBDPID.manifoldPressure(reading), let outside = reading(.barometricPressure) {
                manifold - outside
            } else {
                nil
            }
        case .manifold: OBDPID.manifoldPressure(reading)
        case .barometric: reading(.barometricPressure)
        case .airflow: reading(.massAirFlow)
        case .fuelRate: reading(.fuelRate)
        case .battery: reading(.controlModuleVoltage)
        case .throttle: reading(.throttlePosition)
        case .load: reading(.engineLoad)
        case .intake: reading(.intakeAirTemperature)
        case .fuel: reading(.fuelLevel)
        case .mpg: instantMPG(speedKmh: reading(.speed),
                              litersPerHour: reading(.fuelRate) ?? reading(.massAirFlow).map(OBDPID.litersPerHour(airFlow:)))
        case .shortTrim: reading(.shortTermFuelTrim)
        case .longTrim: reading(.longTermFuelTrim)
        case .tripMiles: trip?.miles
        case .tripTime: trip?.seconds
        }
    }

    public enum Tone: Equatable, Sendable {
        /// No reading yet.
        case idle
        /// A live value with no good or bad range.
        case live
        case good, cold, warning, danger
    }

    public let kind: Kind
    /// The label under the dial. It names a problem when there is one.
    public var title: String
    public let value: String
    public let unit: String
    /// How full the arc is, 0 to 1, rounded to whole percents so tiny changes don't redraw it.
    public let fraction: Double
    public let tone: Tone

    /// Longest first: CarPlay shows the longest label that fits under the dial.
    public var titleVariants: [String] {
        switch title {
        case "Engine Temp": ["Engine Temperature", title]
        case "Oil Temp": ["Oil Temperature", title]
        default: [title]
        }
    }

    /// Coolant below this (°C, about 160 °F) is still warming up.
    public static let coolantWarmCelsius = 71.0

    /// `value` comes from `raw(_:reading:trip:)`. `coolantHot` is the alert state,
    /// so the dial stays red until the engine has properly cooled.
    public static func make(_ kind: Kind, raw: Double?, coolantHot: Bool = false) -> CarPlayGauge {
        let name: String
        let unit: String
        switch kind {
        case .coolant: (name, unit) = ("Engine Temp", "°F")
        case .oil: (name, unit) = ("Oil Temp", "°F")
        case .boost: (name, unit) = ("Boost", "psi")
        case .manifold: (name, unit) = ("Manifold", "psi")
        case .barometric: (name, unit) = ("Barometric", "psi")
        case .airflow: (name, unit) = ("Air Flow", "g/s")
        case .fuelRate: (name, unit) = ("Fuel Rate", "gal/h")
        case .battery: (name, unit) = ("Battery", "volts")
        case .throttle: (name, unit) = ("Throttle", "open")
        case .load: (name, unit) = ("Engine Load", "load")
        case .intake: (name, unit) = ("Intake Air", "°F")
        case .fuel: (name, unit) = ("Fuel", "tank")
        case .mpg: (name, unit) = ("MPG", "live")
        case .shortTrim: (name, unit) = ("Short Trim", "fuel")
        case .longTrim: (name, unit) = ("Long Trim", "fuel")
        case .tripMiles: (name, unit) = ("Trip", "mi")
        case .tripTime: (name, unit) = ("Trip Time", (raw ?? 0) >= 3600 ? "h:mm" : "min")
        }
        guard let raw, raw.isFinite else {
            return CarPlayGauge(kind: kind, title: name, value: "–", unit: unit, fraction: 0, tone: .idle)
        }

        var title = name
        var tone = Tone.live
        let text: String
        let fraction: Double
        switch kind {
        case .coolant:
            let fahrenheit = raw * 9 / 5 + 32
            text = whole(fahrenheit)
            // Starts at 40 °F so a cold engine still shows some blue.
            fraction = (fahrenheit - 40) / 220
            if coolantHot || raw >= DriveAlerts.coolantHotCelsius {
                (title, tone) = ("Engine · HOT", .danger)
            } else if raw < coolantWarmCelsius {
                (title, tone) = ("Engine · Warming", .cold)
            } else {
                tone = .good
            }
        case .fuel:
            text = whole(raw) + "%"
            fraction = raw / 100
            if raw <= 8 {
                (title, tone) = ("Fuel · Very Low", .danger)
            } else if raw <= 15 {
                (title, tone) = ("Fuel · Low", .warning)
            } else {
                tone = .good
            }
        case .mpg:
            text = whole(raw)
            fraction = raw / 40
        case .battery:
            text = String(format: "%.1f", raw)
            fraction = (raw - 10) / 6
            if raw < 11.8 {
                (title, tone) = ("Battery · Very Low", .danger)
            } else if raw < 12.2 {
                (title, tone) = ("Battery · Low", .warning)
            } else if raw > 15.2 {
                (title, tone) = ("Battery · High", .warning)
            } else {
                tone = .good
            }
        case .load, .throttle:
            text = whole(raw) + "%"
            fraction = raw / 100
        case .intake:
            let fahrenheit = raw * 9 / 5 + 32
            text = whole(fahrenheit)
            fraction = fahrenheit / 160
        case .oil:
            let fahrenheit = raw * 9 / 5 + 32
            text = whole(fahrenheit)
            fraction = (fahrenheit - 40) / 260
        case .boost:
            let psi = raw * psiPerKilopascal
            text = oneDecimal(psi)
            fraction = psi / 22
        case .manifold:
            let psi = raw * psiPerKilopascal
            text = oneDecimal(psi)
            fraction = psi / 37 // the most this reading can say
        case .barometric:
            let psi = raw * psiPerKilopascal
            text = oneDecimal(psi)
            fraction = psi / 16
        case .airflow:
            text = raw >= 100 ? whole(raw) : oneDecimal(raw)
            fraction = raw / 250
        case .fuelRate:
            let gallons = raw * 0.264172
            text = oneDecimal(gallons)
            fraction = gallons / 10
        case .shortTrim, .longTrim:
            // Zero sits in the middle of the arc.
            text = (raw > 0.05 ? "+" : "") + oneDecimal(raw) + "%"
            fraction = (raw + 25) / 50
        case .tripMiles:
            text = oneDecimal(raw)
            fraction = raw / 100
        case .tripTime:
            let minutes = Int(raw) / 60
            text = minutes >= 60 ? String(format: "%d:%02d", minutes / 60, minutes % 60) : String(minutes)
            fraction = raw / 7200
        }
        return CarPlayGauge(kind: kind, title: title, value: text, unit: unit,
                            fraction: (min(1, max(0, fraction)) * 100).rounded() / 100, tone: tone)
    }

    private static let psiPerKilopascal = 0.145038

    /// Miles per gallon right now. 0 when stopped; capped at 99, which is what coasting with the fuel cut off reads.
    public static func instantMPG(speedKmh: Double?, litersPerHour: Double?) -> Double? {
        guard let speedKmh, let litersPerHour else { return nil }
        if speedKmh < 1 { return 0 }
        let gallonsPerHour = litersPerHour * 0.264172
        guard gallonsPerHour > 0.01 else { return 99 }
        return min(99, speedKmh / 1.609344 / gallonsPerHour)
    }

    private static func oneDecimal(_ value: Double) -> String {
        let text = String(format: "%.1f", value)
        return text == "-0.0" ? "0.0" : text
    }

    private static func whole(_ value: Double) -> String {
        String(Int(value.rounded()))
    }
}
