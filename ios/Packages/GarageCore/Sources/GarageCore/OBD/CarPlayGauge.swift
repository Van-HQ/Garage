import Foundation

/// What one CarPlay dial shows. The rules live here so they can be tested; the app only draws them.
public struct CarPlayGauge: Equatable, Sendable {
    public enum Kind: CaseIterable, Sendable {
        /// In screen order. CarPlay's grid takes eight at most, which a wide screen shows as two rows
        /// of four: driving on top, temperatures and levels below.
        case speed, rpm, throttle, load, coolant, intake, fuel, battery

        public var pid: OBDPID {
            switch self {
            case .speed: .speed
            case .rpm: .rpm
            case .coolant: .coolantTemperature
            case .fuel: .fuelLevel
            case .battery: .controlModuleVoltage
            case .load: .engineLoad
            case .throttle: .throttlePosition
            case .intake: .intakeAirTemperature
            }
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

    /// Coolant below this (°C, about 160 °F) is still warming up.
    public static let coolantWarmCelsius = 71.0

    /// `raw` is in OBD units (km/h, °C, %, volts). `coolantHot` is the alert state,
    /// so the dial stays red until the engine has properly cooled.
    public static func make(_ kind: Kind, raw: Double?, coolantHot: Bool = false) -> CarPlayGauge {
        let name: String
        let unit: String
        switch kind {
        case .speed: (name, unit) = ("Speed", "mph")
        case .rpm: (name, unit) = ("RPM", "rpm")
        case .coolant: (name, unit) = ("Coolant", "°F")
        case .fuel: (name, unit) = ("Fuel", "tank")
        case .battery: (name, unit) = ("Battery", "volts")
        case .load: (name, unit) = ("Engine load", "load")
        case .throttle: (name, unit) = ("Throttle", "open")
        case .intake: (name, unit) = ("Intake air", "°F")
        }
        guard let raw, raw.isFinite else {
            return CarPlayGauge(kind: kind, title: name, value: "–", unit: unit, fraction: 0, tone: .idle)
        }

        var title = name
        var tone = Tone.live
        let text: String
        let fraction: Double
        switch kind {
        case .speed:
            let mph = raw * 0.621371
            text = whole(mph)
            fraction = mph / 120
        case .rpm:
            text = whole(raw)
            fraction = raw / 6000
        case .coolant:
            let fahrenheit = raw * 9 / 5 + 32
            text = whole(fahrenheit)
            // Starts at 40 °F so a cold engine still shows some blue.
            fraction = (fahrenheit - 40) / 220
            if coolantHot || raw >= DriveAlerts.coolantHotCelsius {
                (title, tone) = ("Coolant · HOT", .danger)
            } else if raw < coolantWarmCelsius {
                (title, tone) = ("Coolant · warming", .cold)
            } else {
                tone = .good
            }
        case .fuel:
            text = whole(raw) + "%"
            fraction = raw / 100
            if raw <= 8 {
                (title, tone) = ("Fuel · very low", .danger)
            } else if raw <= 15 {
                (title, tone) = ("Fuel · low", .warning)
            } else {
                tone = .good
            }
        case .battery:
            text = String(format: "%.1f", raw)
            fraction = (raw - 10) / 6
            if raw < 11.8 {
                (title, tone) = ("Battery · very low", .danger)
            } else if raw < 12.2 {
                (title, tone) = ("Battery · low", .warning)
            } else if raw > 15.2 {
                (title, tone) = ("Battery · high", .warning)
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
        }
        return CarPlayGauge(kind: kind, title: title, value: text, unit: unit,
                            fraction: (min(1, max(0, fraction)) * 100).rounded() / 100, tone: tone)
    }

    private static func whole(_ value: Double) -> String {
        String(Int(value.rounded()))
    }
}
