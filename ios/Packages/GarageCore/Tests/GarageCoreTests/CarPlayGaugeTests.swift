import XCTest
@testable import GarageCore

final class CarPlayGaugeTests: XCTestCase {
    func testConvertsUnits() {
        XCTAssertEqual(CarPlayGauge.make(.oil, raw: 90).value, "194")
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 50).value, "122")
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 13.83).value, "13.8")
        XCTAssertEqual(CarPlayGauge.make(.fuel, raw: 67.1).value, "67%")
        XCTAssertEqual(CarPlayGauge.make(.manifold, raw: 101).value, "14.6")
        XCTAssertEqual(CarPlayGauge.make(.fuelRate, raw: 10).value, "2.6")
        XCTAssertEqual(CarPlayGauge.make(.shortTrim, raw: 2.34).value, "+2.3%")
        XCTAssertEqual(CarPlayGauge.make(.tripTime, raw: 725).value, "12")
        XCTAssertEqual(CarPlayGauge.make(.tripTime, raw: 3900).value, "1:05")
        XCTAssertEqual(CarPlayGauge.make(.tripTime, raw: 3900).unit, "h:mm")
    }

    func testBoostIsPressureAboveOutsideAir() {
        func boost(_ values: [OBDPID: Double]) -> Double? {
            CarPlayGauge.raw(.boost, reading: { values[$0] }, trip: nil)
        }
        XCTAssertEqual(boost([.intakeManifoldPressure: 181, .barometricPressure: 101]), 80)
        XCTAssertEqual(CarPlayGauge.make(.boost, raw: 80).value, "11.6")
        XCTAssertEqual(CarPlayGauge.make(.boost, raw: -60).value, "-8.7")
        XCTAssertEqual(CarPlayGauge.make(.boost, raw: -60).fraction, 0)
        XCTAssertNil(boost([.intakeManifoldPressure: 181]))
        XCTAssertEqual(boost([.intakeManifoldPressureWide: 181, .barometricPressure: 101]), 80)
    }

    func testTwoScreensOfEightWithNoRepeatsOrSpeed() {
        let all = CarPlayGauge.Screen.allCases.flatMap(\.kinds)
        XCTAssertEqual(CarPlayGauge.Screen.allCases.map(\.kinds.count), [8, 8])
        // Fuel is off screen for now (Live MPG took its spot, 2026-12-04) but kept so it can come back.
        XCTAssertEqual(all, CarPlayGauge.Kind.allCases.filter { $0 != .fuel })
    }

    func testTripDialsAreIdleWhenNothingIsRecording() {
        XCTAssertNil(CarPlayGauge.raw(.tripMiles, reading: { _ in 1 }, trip: nil))
        XCTAssertEqual(CarPlayGauge.raw(.tripTime, reading: { _ in nil }, trip: (2, 90)), 90)
    }

    func testFuelRateDecodes() {
        XCTAssertEqual(OBDPID.fuelRate.command, "015E")
        XCTAssertEqual(OBDPID.fuelRate.decode([0x01, 0x2C]), 15) // (256 + 44) / 20 litres an hour
        XCTAssertNil(OBDPID.fuelRate.decode([0x01]))
    }

    func testMissingReadingIsIdle() {
        let gauge = CarPlayGauge.make(.airflow, raw: nil)
        XCTAssertEqual(gauge.value, "–")
        XCTAssertEqual(gauge.tone, .idle)
        XCTAssertEqual(gauge.fraction, 0)
    }

    func testLabelsOfferTheLongNameFirst() {
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 90).titleVariants, ["Engine Temperature", "Engine Temp"])
        XCTAssertEqual(CarPlayGauge.make(.airflow, raw: 1).titleVariants, ["Air Flow"])
    }

    func testArcStaysInRange() {
        XCTAssertEqual(CarPlayGauge.make(.airflow, raw: 900).fraction, 1)
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: -20).fraction, 0)
    }

    func testColdEngineStillShowsAnArc() {
        XCTAssertGreaterThan(CarPlayGauge.make(.coolant, raw: 22).fraction, 0.1)
    }

    func testCoolantColors() {
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 50).tone, .cold)
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 90).tone, .good)
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 112).title, "Engine · HOT")
        // Still red while the alert hasn't cleared.
        XCTAssertEqual(CarPlayGauge.make(.coolant, raw: 107, coolantHot: true).tone, .danger)
    }

    func testFuelAndBatteryWarnings() {
        XCTAssertEqual(CarPlayGauge.make(.fuel, raw: 15).tone, .warning)
        XCTAssertEqual(CarPlayGauge.make(.fuel, raw: 8).tone, .danger)
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 12.0).tone, .warning)
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 11.5).tone, .danger)
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 15.5).title, "Battery · High")
        XCTAssertEqual(CarPlayGauge.make(.battery, raw: 12.6).tone, .good)
    }

    func testTinyChangesDoNotRedraw() {
        XCTAssertEqual(CarPlayGauge.make(.airflow, raw: 130.1), CarPlayGauge.make(.airflow, raw: 130.3))
    }
}

final class WideManifoldPressureTests: XCTestCase {
    func testDecodesSensorA() {
        // 0x0BE0 / 32 = 95 kPa
        XCTAssertEqual(ELM327.parseLiveData("41 87 01 0B E0 00 00", for: .intakeManifoldPressureWide), 95)
        XCTAssertEqual(ELM327.parseLiveData("7E8 07 41 87 03 0B E0 0C 00", for: .intakeManifoldPressureWide), 95)
    }

    func testFallsBackToSensorBAndSkipsNoSensor() {
        XCTAssertEqual(ELM327.parseLiveData("41 87 02 00 00 0C 80", for: .intakeManifoldPressureWide), 100)
        XCTAssertNil(ELM327.parseLiveData("41 87 00 00 00 00 00", for: .intakeManifoldPressureWide))
        XCTAssertNil(ELM327.parseLiveData("NO DATA", for: .intakeManifoldPressureWide))
    }

    func testRoundTrips() {
        let bytes = OBDPID.intakeManifoldPressureWide.encode(181)
        XCTAssertEqual(OBDPID.intakeManifoldPressureWide.decode(bytes), 181)
    }
}

final class LiveMPGTests: XCTestCase {
    func testInstantMPG() {
        // 60 mph burning 2.5 gal/h is 24 mpg.
        let mpg = CarPlayGauge.instantMPG(speedKmh: 96.56064, litersPerHour: 2.5 / 0.264172)
        XCTAssertEqual(mpg ?? 0, 24, accuracy: 0.01)
        XCTAssertEqual(CarPlayGauge.instantMPG(speedKmh: 0, litersPerHour: 3), 0)
        XCTAssertEqual(CarPlayGauge.instantMPG(speedKmh: 80, litersPerHour: 0), 99)
        XCTAssertNil(CarPlayGauge.instantMPG(speedKmh: 80, litersPerHour: nil))
        XCTAssertEqual(CarPlayGauge.make(.mpg, raw: 23.6).value, "24")
        XCTAssertEqual(CarPlayGauge.Screen.drive.kinds.count, 8)
        XCTAssertTrue(CarPlayGauge.Screen.drive.kinds.contains(.mpg))
    }

    func testMPGFallsBackToAirFlow() {
        let raw = CarPlayGauge.raw(.mpg, reading: { pid in
            switch pid { case .speed: 96.56064; case .massAirFlow: 20; default: nil }
        }, trip: nil)
        XCTAssertNotNil(raw)
    }
}
