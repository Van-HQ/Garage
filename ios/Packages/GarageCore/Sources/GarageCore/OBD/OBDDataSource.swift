import Foundation

public enum OBDConnectionState: Equatable, Sendable {
    case disconnected
    case connecting
    /// Connected and reading. `adapter` is a name to show, such as "OBDLink CX".
    case connected(adapter: String)
    case failed(String)
}

public enum OBDEvent: Sendable {
    case state(OBDConnectionState)
    case readings([OBDReading])
}

/// Where live vehicle data comes from. The simulator implements this today; the
/// Bluetooth LE adapter will implement the same protocol, so screens, trip
/// logging and CarPlay never know which one they are talking to.
public protocol OBDDataSource: Sendable {
    /// A name for the source itself, shown before it connects.
    var displayName: String { get }

    /// Connects and streams events. Reading starts when the stream is iterated
    /// and stops (and disconnects) when the consumer stops iterating.
    func events() -> AsyncStream<OBDEvent>

    /// Stored trouble codes, such as ["P0456"]. Empty when the car has none.
    func readTroubleCodes() async throws -> [String]

    /// Clears stored codes and turns off the check-engine light.
    func clearTroubleCodes() async throws

    /// The snapshot saved with a trouble code. Nil when the car has none.
    func readFreezeFrame() async throws -> FreezeFrame?

    /// The emissions self-tests the car has, and whether each has finished.
    func readReadiness() async throws -> [ReadinessMonitor]

    /// The live-data PIDs the car says it can answer. Empty when unknown.
    func readSupportedPIDs() async throws -> [UInt8]
}

public extension OBDDataSource {
    func readSupportedPIDs() async throws -> [UInt8] { [] }
}
