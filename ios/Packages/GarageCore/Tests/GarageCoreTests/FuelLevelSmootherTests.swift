import XCTest
@testable import GarageCore

final class FuelLevelSmootherTests: XCTestCase {
    func testAveragesTheLastTwoMinutes() {
        var smoother = FuelLevelSmoother()
        let t0 = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(smoother.add(60, at: t0), 60)
        XCTAssertEqual(smoother.add(40, at: t0.addingTimeInterval(5)), 50)
        // The first reading falls out of the window.
        XCTAssertEqual(smoother.add(50, at: t0.addingTimeInterval(121)), 45)
    }
}
