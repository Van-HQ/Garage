import Foundation

/// The readings the car saved at the moment it set a trouble code (OBD-II service 02).
public struct FreezeFrame: Equatable, Sendable {
    public struct Value: Equatable, Sendable {
        public let pid: OBDPID
        /// In the standard's units (km/h, °C, %), like live readings.
        public let value: Double
        public init(pid: OBDPID, value: Double) { self.pid = pid; self.value = value }
    }

    /// The code that caused the snapshot.
    public let code: String
    public let values: [Value]

    public init(code: String, values: [Value]) {
        self.code = code
        self.values = values
    }

    /// What is asked for. A car skips any it didn't save.
    static let pids: [OBDPID] = [.speed, .rpm, .coolantTemperature, .engineLoad]
}

/// One of the emissions self-tests the car runs as it is driven.
public struct ReadinessMonitor: Equatable, Sendable, Identifiable {
    public let name: String
    public let isReady: Bool
    public var id: String { name }

    public init(name: String, isReady: Bool) {
        self.name = name
        self.isReady = isReady
    }
}

extension ELM327 {
    /// The data bytes after "<service> <pid>" on each line that has them, one entry per answering module.
    private static func payloads(in reply: String, service: UInt8, pid: UInt8) -> [[UInt8]] {
        reply.split(whereSeparator: \.isNewline).compactMap { line in
            let text = line.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty, text.allSatisfy({ $0.isHexDigit || $0 == " " }) else { return nil }
            let bytes = hexBytes(in: text)
            guard bytes.count > 2,
                  let marker = (0..<(bytes.count - 1)).first(where: { bytes[$0] == service && bytes[$0 + 1] == pid })
            else { return nil }
            return Array(bytes[(marker + 2)...])
        }
    }

    /// Reads the reply to "020200", such as "42 02 00 04 56": a frame number, then the code.
    /// Nil when no snapshot is stored.
    public static func parseFreezeFrameCode(_ reply: String) -> String? {
        for data in payloads(in: reply, service: 0x42, pid: 0x02) where data.count >= 3 {
            if let code = troubleCode(data[1], data[2]) { return code }
        }
        return nil
    }

    /// Reads one snapshot value, such as "42 0D 00 3D": a frame number, then the usual data bytes.
    public static func parseFreezeFrameValue(_ reply: String, for pid: OBDPID) -> Double? {
        for data in payloads(in: reply, service: 0x42, pid: pid.rawValue) where !data.isEmpty {
            if let value = pid.decode(Array(data.dropFirst())) { return value }
        }
        return nil
    }

    /// Reads the reply to "0101" (SAE J1979). Only tests the car says it has are returned.
    /// With several modules answering, a test is ready only if every module that has it says so.
    public static func parseReadiness(_ reply: String) -> [ReadinessMonitor] {
        // Byte B: the low bits say "supported", the high bits "not finished".
        let common = ["Misfire", "Fuel system", "Components"]
        // Bytes C and D, by bit, for petrol engines. Bit 4 is left out: its meaning varies by model year.
        let petrol: [(bit: Int, name: String)] = [
            (0, "Catalyst"), (1, "Heated catalyst"), (2, "EVAP system"), (3, "Secondary air"),
            (5, "Oxygen sensors"), (6, "O2 sensor heater"), (7, "EGR / VVT"),
        ]
        var ready: [String: Bool] = [:]
        for data in payloads(in: reply, service: 0x41, pid: 0x01) where data.count >= 4 {
            let (b, c, d) = (data[1], data[2], data[3])
            for (bit, name) in common.enumerated() where b & (1 << bit) != 0 {
                ready[name] = (ready[name] ?? true) && b & (1 << (bit + 4)) == 0
            }
            // Diesels use C and D for different tests.
            guard b & 0x08 == 0 else { continue }
            for test in petrol where c & (1 << test.bit) != 0 {
                ready[test.name] = (ready[test.name] ?? true) && d & (1 << test.bit) == 0
            }
        }
        return (common + petrol.map(\.name)).compactMap { name in
            ready[name].map { ReadinessMonitor(name: name, isReady: $0) }
        }
    }
}
