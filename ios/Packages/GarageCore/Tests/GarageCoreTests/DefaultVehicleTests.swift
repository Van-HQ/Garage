import XCTest
@testable import GarageCore

final class DefaultVehicleTests: XCTestCase {
    private func vehicle(_ name: String) -> Vehicle {
        Vehicle(id: UUID(), userID: UUID(), name: name, make: "Toyota", model: "", year: 2024,
                currentMileage: 0, mileageUpdatedAt: Date(), avgDailyMiles: 25, createdAt: Date())
    }

    func testFoundByEitherNameBeforeAnIdIsSaved() {
        let rav4 = vehicle("RAV4")
        for name in ["Isla", "buddy", " ISLA "] {
            let truck = vehicle(name)
            XCTAssertEqual(DefaultVehicle.first([rav4, truck], saved: nil).map(\.id), [truck.id, rav4.id])
        }
    }

    func testSavedIdSurvivesARename() {
        let rav4 = vehicle("Isla"), truck = vehicle("Anything else")
        XCTAssertEqual(DefaultVehicle.first([rav4, truck], saved: truck.id).first?.id, truck.id)
    }

    func testUnknownSavedIdFallsBackToNameThenToTheGivenOrder() {
        let rav4 = vehicle("RAV4"), truck = vehicle("Isla"), other = vehicle("Other")
        XCTAssertEqual(DefaultVehicle.id(in: [rav4, truck], saved: UUID()), truck.id)
        XCTAssertNil(DefaultVehicle.id(in: [rav4, other], saved: UUID()))
        XCTAssertEqual(DefaultVehicle.first([rav4, other], saved: nil).map(\.id), [rav4.id, other.id])
    }
}
