import XCTest
@testable import OpenspotCore

final class ListedThemeTests: XCTestCase {
    private func look(_ name: String, isBuiltIn: Bool = false, isUsed: Bool = false) -> ListedTheme {
        ListedTheme(name: name, isBuiltIn: isBuiltIn, isUsed: isUsed, theme: Theme())
    }

    private func skin(theme: String?) -> Skin {
        var skin = Skin(stickersIn: URL(fileURLWithPath: "/nowhere/Mine.skin"))
        skin.theme = theme
        return skin
    }

    func testASkinOfAThemeIsWornByThatLookAlone() {
        XCTAssertTrue(look("Dusk").isWorn(by: skin(theme: "Dusk")))
        XCTAssertFalse(look("Dawn", isUsed: true).isWorn(by: skin(theme: "Dusk")))
    }

    func testASkinOfNoThemeIsWornByYourLookInUseAndNeverByABuiltInOne() {
        XCTAssertTrue(look("Dusk", isUsed: true).isWorn(by: skin(theme: nil)))
        XCTAssertFalse(look("Dusk").isWorn(by: skin(theme: nil)))
        XCTAssertFalse(look("Openspot", isBuiltIn: true, isUsed: true).isWorn(by: skin(theme: nil)))
    }
}
