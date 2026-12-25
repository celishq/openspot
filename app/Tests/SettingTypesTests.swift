import XCTest
@testable import OpenspotCore

final class SettingTypesTests: XCTestCase {
    func testEachSettingOfTheSpotsOfTheProjectTakesItsDefaultAndEachOfItsOptions() throws {
        var checked = 0
        for name in ["core", "store", "admin", "examples"] {
            let scripts = try SpotsFolder(url: Repo.root.appendingPathComponent(name)).scan().scripts
            XCTAssertFalse(scripts.isEmpty, name)
            for spot in scripts {
                for setting in spot.settings {
                    for value in [setting.defaultValue].compactMap(\.self) + setting.options {
                        XCTAssertNil(setting.fault(settingTo: value), "\(spot.id) \(setting.id)")
                        checked += 1
                    }
                }
            }
        }
        XCTAssertGreaterThan(checked, 20)
    }
}
