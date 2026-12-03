import XCTest
@testable import OpenspotCore

final class InstallEventTests: PanelCase {
    private var client: URL!

    override func setUp() async throws {
        try await super.setUp()
        client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try FileManager.default.createDirectory(at: client.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot"), to: client)
        takeCalls()
    }

    private var heard: [String] {
        ((try? String(contentsOf: folder.appendingPathComponent("heard"), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    private func spot(_ name: String, toml: String, _ body: String) throws {
        try script(name, toml: "title = '\(name.capitalized)'\n\(toml)", "\(TestSpot.event)\necho \"\(name) $ev\" >> '\(folder.appendingPathComponent("heard").path)'\n\(body)")
    }

    func testAnInstalledSpotThatOpensItselfOnTheEventCanPushAPageOnIt() async throws {
        try spot("setup", toml: "pages = ['setup']\n[on]\n\"spot.install\" = true\n\"sheet.open\" = true", """
        case "$1" in
          spot.install) '\(client.path)' spot open setup && '\(client.path)' route push setup ;;
          *) printf 'item=a\\ntitle=A\\n' ;;
        esac
        """)
        await model.reload()

        model.showInstalled("setup")

        try await wait("the setup page of the installed spot") { self.model.openSheetID == "setup" && self.model.flow.current?.route == "setup" }
        try await wait("the end of its runs") { !self.model.runs.isShowing && self.model.sheets["setup"]?.calls.isEmpty == true }
        XCTAssertEqual(heard.filter { $0 == "setup spot.install" }.count, 1)
    }

    func testAnInstalledSpotWithNoSheetThatDoesNotAskForTheEventIsSelectedAndHearsNone() async throws {
        try spot("launch", toml: "", "")
        await model.reload()

        model.showInstalled("launch")

        try await wait("the panel") { self.model.isShown }
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.selectedEntry?.id, "launch")
        try await wait("the end of its runs") { !self.model.runs.isShowing && self.model.sheets["launch"]?.calls.isEmpty == true }
        XCTAssertFalse(heard.contains { $0.hasSuffix("spot.install") }, "\(heard)")
    }

    func testAnInstalledSheetSpotThatDoesNotOpenItselfIsSelectedWithNoSheet() async throws {
        try spot("quiet", toml: "[on]\n\"spot.install\" = true\n\"sheet.open\" = true", "printf 'item=a\\ntitle=A\\n'")
        await model.reload()

        model.showInstalled("quiet")

        try await wait("the end of its runs") { self.heard.contains("quiet spot.install") && !self.model.runs.isShowing && self.model.sheets["quiet"]?.calls.isEmpty == true }
        XCTAssertTrue(model.isShown)
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.selectedEntry?.id, "quiet")
    }

    func testAnInstallHandlerCannotOpenAnotherSpot() async throws {
        let errors = folder.appendingPathComponent("errors")
        try spot("other", toml: "[on]\n\"sheet.open\" = true", "printf 'item=o\\ntitle=O\\n'")
        try spot("stranger", toml: "[on]\n\"spot.install\" = true", """
        case "$1" in
          spot.install) '\(client.path)' spot open other 2> '\(errors.path)' ;;
        esac
        """)
        await model.reload()

        model.showInstalled("stranger")

        try await wait("the refusal") { ((try? String(contentsOf: errors, encoding: .utf8)) ?? "").contains("other") }
        try await wait("the end of its runs") { !self.model.runs.isShowing && self.model.sheets["stranger"]?.calls.isEmpty == true }
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.selectedEntry?.id, "stranger")
    }

    func testAnInstallThatOpensItselfKeepsTheOpenSheet() async throws {
        try await openList()
        try await openPage()
        try spot("fresh", toml: "[on]\n\"spot.install\" = true\n\"sheet.open\" = true", """
        case "$1" in
          spot.install) '\(client.path)' spot open fresh ;;
          *) printf 'item=f\\ntitle=F\\n' ;;
        esac
        """)
        await model.reload()

        model.showInstalled("fresh")

        try await wait("the end of its runs") { self.heard.contains("fresh spot.install") && self.model.sheets["fresh"]?.calls.isEmpty == true }
        XCTAssertEqual(model.openSheetID, "list")
        XCTAssertEqual(titles, ["Detail a"])
    }

    func testAnInstallWorksTheHintOutOnce() async throws {
        try spot("notes", toml: "", "")
        try spot("mail", toml: "", "")
        try await model.reloadOnGrid()
        model.isShown = true
        model.followHint()
        await Task { @MainActor in }.value
        try spot("fresh", toml: "", "")
        await model.reload()
        let takes = model.hintTakes

        model.showInstalled("fresh")
        await Task { @MainActor in }.value

        XCTAssertEqual(model.hintTakes - takes, 1)
    }

    func testAnInstallKeepsTheOpenSheetAndPutsTheSpotOnTopUnderIt() async throws {
        try await openList()
        try await openPage()
        try spot("fresh", toml: "", "")
        await model.reload()

        let top = model.showInstalled("fresh")

        XCTAssertEqual(top, .placed(off: []))
        XCTAssertEqual(model.openSheetID, "list")
        XCTAssertEqual(titles, ["Detail a"])
        XCTAssertEqual(model.placements.first { $0.row == 0 && $0.column == 0 }.map { model.visible[$0.index].id }, "fresh")
    }
}
