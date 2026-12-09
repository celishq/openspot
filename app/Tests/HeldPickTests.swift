import XCTest
@testable import OpenspotCore

@MainActor
final class HeldPickTests: PanelCase {
    func testAPickOfASpotThatRunsOnceClosesThePanelWhenItEndsNotAtItsFirstFrame() async throws {
        let f = folder.path
        try script("once", toml: "title = 'Once'", """
        case "$1" in
          press)
            printf 'frame=\\ndetail=Working\\n---\\n'
            : > '\(f)/printed'
            until [ -f '\(f)/go' ]; do /bin/sleep 0.05; done
            ;;
          *) printf 'item=hold\\ntitle=Hold\\n' ;;
        esac
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("once", moving: true)
        try await wait("the open sheet") { self.model.openSheetID == "once" && self.model.transition.phase == .open && self.titles == ["Hold"] }
        let entry = try XCTUnwrap(model.openEntry)

        model.pick(try XCTUnwrap(model.openItems?.shown.first), of: entry)
        try await wait("the first frame") { FileManager.default.fileExists(atPath: f + "/printed") }
        XCTAssertEqual(host.dismissals, 0)
        FileManager.default.createFile(atPath: f + "/go", contents: Data())

        try await wait("the close") { self.host.dismissals == 1 }
    }
}
