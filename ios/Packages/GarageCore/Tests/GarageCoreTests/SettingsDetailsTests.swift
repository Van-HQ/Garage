import XCTest
@testable import GarageCore

final class SettingsDetailsTests: XCTestCase {
    private func type(_ name: String, vehicle: UUID?) -> MaintenanceType {
        MaintenanceType(id: UUID(), userID: UUID(), vehicleID: vehicle, name: name, createdAt: Date())
    }

    func testPresetsDoNotDoubleUp() {
        let truck = UUID(), rav = UUID()
        let existing = [type("tire rotation", vehicle: nil), type("Car Wash", vehicle: truck)]
        func names(_ vehicle: UUID?) -> [String] {
            MaintenancePreset.missing(MaintenancePreset.tacoma2024, from: existing, vehicleID: vehicle).map(\.name)
        }
        XCTAssertFalse(names(rav).contains("Tire Rotation"))   // already covers every vehicle
        XCTAssertTrue(names(rav).contains("Car Wash"))         // only the truck has it
        XCTAssertFalse(names(truck).contains("Car Wash"))
        XCTAssertFalse(names(nil).contains("Car Wash"))        // "all vehicles" would double the truck's
    }

    func testCategoryIconsMatchTheWebApp() {
        XCTAssertEqual(MaintenanceCategory.allCases.map(\.iconKey),
                       ["droplet", "circle-dot", "sparkles", "wand-2", "clipboard-check", "wrench"])
    }

    func testTypeDetailsValidation() {
        let blank = TypeDetails(name: "  ", category: .oil, intervalMiles: "5,000", intervalDays: "", vehicleID: nil)
        XCTAssertEqual(blank?.name, "Oil Change")
        XCTAssertEqual(blank?.intervalMiles, 5000)
        XCTAssertNil(blank?.intervalDays)
        XCTAssertNil(TypeDetails(name: "x", category: .oil, intervalMiles: "0", intervalDays: "", vehicleID: nil))
        XCTAssertNil(TypeDetails(name: "x", category: .oil, intervalMiles: "", intervalDays: "soon", vehicleID: nil))
        XCTAssertEqual(MaintenancePreset.common.map { $0.details(vehicleID: nil).name }.count, 10)
    }

    func testLogEditValidation() {
        let edit = LogEdit(typeID: nil, title: "Oil", notes: " ok ", cost: "", mileage: "8,600", performedAt: Date())
        XCTAssertEqual(edit?.mileage, 8600)
        XCTAssertNil(edit?.cost)
        XCTAssertNil(LogEdit(typeID: nil, title: "Oil", notes: "", cost: "", mileage: "", performedAt: Date()))
        XCTAssertNil(LogEdit(typeID: nil, title: "Oil", notes: "", cost: "-1", mileage: "5", performedAt: Date()))
    }
}
