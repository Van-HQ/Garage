import XCTest
@testable import GarageCore

final class DiagnosticsTests: XCTestCase {
    func testFreezeFrameCode() {
        XCTAssertEqual(ELM327.parseFreezeFrameCode("42 02 00 04 56"), "P0456")
        XCTAssertNil(ELM327.parseFreezeFrameCode("42 02 00 00 00"))
        XCTAssertNil(ELM327.parseFreezeFrameCode("NO DATA"))
        // A second module with nothing stored must not hide the first one's code, in either order.
        XCTAssertEqual(ELM327.parseFreezeFrameCode("42 02 00 00 00\r42 02 00 01 33"), "P0133")
    }

    func testFreezeFrameValuesSkipTheFrameNumber() {
        XCTAssertEqual(ELM327.parseFreezeFrameValue("42 0D 00 3D", for: .speed), 61)
        XCTAssertEqual(ELM327.parseFreezeFrameValue("42 0C 00 19 C8", for: .rpm), 1650)
        XCTAssertNil(ELM327.parseFreezeFrameValue("42 0C 00 19", for: .rpm))
        XCTAssertNil(ELM327.parseFreezeFrameValue("41 0D 3D", for: .speed))
    }

    func testReadinessListsOnlySupportedTests() {
        let monitors = ELM327.parseReadiness("41 01 81 07 65 04")
        XCTAssertEqual(monitors.map(\.name), ["Misfire", "Fuel system", "Components", "Catalyst", "EVAP system", "Oxygen sensors", "O2 sensor heater"])
        XCTAssertEqual(monitors.filter { !$0.isReady }.map(\.name), ["EVAP system"])
    }

    func testReadinessMergesModules() {
        // The second module has only "Components", and hasn't finished it.
        let monitors = ELM327.parseReadiness("41 01 00 07 00 00\r41 01 00 44 00 00")
        XCTAssertEqual(monitors.first { $0.name == "Components" }?.isReady, false)
        XCTAssertEqual(monitors.first { $0.name == "Misfire" }?.isReady, true)
    }

    func testReadinessForDieselKeepsOnlyTheSharedTests() {
        XCTAssertEqual(ELM327.parseReadiness("41 01 00 0F FF 00").map(\.name), ["Misfire", "Fuel system", "Components"])
        XCTAssertTrue(ELM327.parseReadiness("NO DATA").isEmpty)
    }

    func testSimulatorGivesASnapshotOnlyWhileACodeIsStored() async throws {
        let source = SimulatedOBDSource()
        let frame = try await source.readFreezeFrame()
        XCTAssertEqual(frame?.code, "P0456")
        XCTAssertEqual(frame?.values.map(\.pid), [.speed, .rpm, .coolantTemperature, .engineLoad])
        try await source.clearTroubleCodes()
        let after = try await source.readFreezeFrame()
        XCTAssertNil(after)
        let monitors = try await source.readReadiness()
        XCTAssertFalse(monitors.isEmpty)
    }
}
