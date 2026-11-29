import XCTest
@testable import GarageCore

final class VehicleDetailsTests: XCTestCase {
    private func make(name: String = "Buddy", year: String = "2024", miles: String = "25") -> VehicleDetails? {
        VehicleDetails(name: name, make: " Toyota ", model: "TRD Sport", year: year, avgDailyMiles: miles)
    }

    func testTrimsAndParses() {
        let details = make(name: "  Buddy ", miles: "25,5")
        XCTAssertEqual(details?.name, "Buddy")
        XCTAssertEqual(details?.make, "Toyota")
        XCTAssertEqual(details?.year, 2024)
        XCTAssertEqual(details?.avgDailyMiles, 25.5)
    }

    func testRejectsWhatCannotBeSaved() {
        XCTAssertNil(make(name: "   "))
        XCTAssertNil(make(year: ""))
        XCTAssertNil(make(year: "24"))
        XCTAssertNil(make(miles: ""))
        XCTAssertNil(make(miles: "-1"))
        XCTAssertNil(make(miles: "inf"))
        XCTAssertNotNil(make(miles: "0"))
    }

    func testMilesText() {
        XCTAssertEqual(VehicleDetails.milesText(25), "25")
        XCTAssertEqual(VehicleDetails.milesText(25.5), "25.5")
    }
}
