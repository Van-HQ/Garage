import XCTest
@testable import GarageCore

final class CarPlayGaugeTests: XCTestCase {
    func testConvertsUnits() {
        XCTAssertEqual(CarPlayGauge.make(.speed, raw: 100).value, "62")
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 50).value, "122")
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 13.83).value, "13.8")
        XCTAssertEqual(CarPlayGauge.make(.fuel, raw: 67.1).value, "67%")
    }

    func testEightGaugesFillTwoRowsOfFour() {
        XCTAssertEqual(CarPlayGauge.Kind.allCases, [.speed, .rpm, .throttle, .load, .coolant, .intake, .fuel, .battery])
        XCTAssertEqual(CarPlayGauge.make(.throttle, raw: 14.2).value, "14%")
        XCTAssertEqual(CarPlayGauge.make(.intake, raw: 25).value, "77")
    }

    func testMissingReadingIsIdle() {
        let gauge = CarPlayGauge.make(.rpm, raw: nil)
        XCTAssertEqual(gauge.value, "–")
        XCTAssertEqual(gauge.tone, .idle)
        XCTAssertEqual(gauge.fraction, 0)
    }

    func testArcStaysInRange() {
        XCTAssertEqual(CarPlayGauge.make(.rpm, raw: 9000).fraction, 1)
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: -20).fraction, 0)
    }

    func testColdEngineStillShowsAnArc() {
        XCTAssertGreaterThan(CarPlayGauge.make(.coolant, raw: 22).fraction, 0.1)
    }

    func testCoolantColors() {
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 50).tone, .cold)
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 90).tone, .good)
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 112).title, "Coolant · HOT")
        // Still red while the alert hasn't cleared.
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 107, coolantHot: true).tone, .danger)
    }

    func testFuelAndBatteryWarnings() {
        XCTAssertEqual(CarPlayGauge.make(.fuel, raw: 15).tone, .warning)
        XCTAssertEqual(CarPlayGauge.make(.fuel, raw: 8).tone, .danger)
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 12.0).tone, .warning)
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 11.5).tone, .danger)
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 15.5).title, "Battery · high")
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 12.6).tone, .good)
    }

    func testTinyChangesDoNotRedraw() {
        XCTAssertEqual(CarPlayGauge.make(.rpm, raw: 1300.1), CarPlayGauge.make(.rpm, raw: 1300.3))
    }
}
