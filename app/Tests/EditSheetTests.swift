import XCTest
@testable import OpenspotCore

@MainActor
final class EditSheetTests: PanelCase {
    private var release: URL {
        folder.appendingPathComponent("release")
    }

    private var heard: URL {
        folder.appendingPathComponent("heard")
    }

    override func setUp() async throws {
        try await super.setUp()
        let app = core.appendingPathComponent("openspot.spot")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        try "[scripts.new]\ntitle = 'New spot'\nedits = 'spots'\n\n[scripts.new.on]\n\"openspot.sheet.open\" = true\n\"new.run\" = true\n\n[scripts.new.bindings]\nnew = { spot = \"openspot/new\" }\n\n[scripts.new.events.run]\n".write(to: app.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        try """
        #!/bin/sh
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nfield=describe\\nvalue=\\n\\nbutton=done\\ntitle=Done\\n' ;;
          new.run) echo "${OPENSPOT_EDIT-new}" >> '\(heard.path)'; printf 'frame=\\nclass=gap-inner\\n\\nfield=describe\\nvalue=heard\\n\\nbutton=done\\ntitle=Done\\n' ;;
          done) while [ ! -f '\(release.path)' ]; do sleep 0.01; done ;;
        esac
        """.writeScript(to: app.appendingPathComponent("new.sh"))
    }

    func testAPressThatAnswersWithNoViewClosesThePanelWhenItsCallEnds() async throws {
        try script("weather", toml: "title = 'Weather'", "printf 'item=a\\ntitle=A\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let weather = try XCTUnwrap(model.cards.first { $0.id == "weather" })
        XCTAssertTrue(model.openEdit(of: weather))
        let id = OwnedSheet.edit.id(of: "weather")
        try await wait("the edit sheet") { self.model.openSheetID == id && self.model.runsByID[id]?.panel?.parts.contains { $0.id == "done" } == true }
        let run = try XCTUnwrap(model.runsByID[id])
        let done = try XCTUnwrap(run.panel?.parts.first { $0.id == "done" })

        model.pressPart(done)
        try await wait("the call of done") { run.calls.contains { $0.handler == "done" } }
        XCTAssertEqual(host.dismissals, 0)
        FileManager.default.createFile(atPath: release.path, contents: Data())

        try await wait("the close") { self.host.dismissals == 1 }
    }

    func testAnOpenEditSheetAndNewSpotHearTheEventThatTheEditSheetEmitsAndAClosedOneDoesNot() async throws {
        for name in ["weather", "cups"] { try script(name, toml: "title = '\(name)'", "printf 'item=a\ntitle=A\n'") }
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let closed = try XCTUnwrap(model.runs.editSheet(of: try XCTUnwrap(model.cards.first { $0.id == "cups" }).spot, isOwn: true))
        XCTAssertTrue(model.openEdit(of: try XCTUnwrap(model.cards.first { $0.id == "weather" })))
        let run = try XCTUnwrap(model.runsByID[OwnedSheet.edit.id(of: "weather")])
        try await wait("the edit sheet") { run.panel?.parts.contains { $0.id == "done" } == true }

        model.runs.emit("run", values: [], from: run.spot, by: nil)

        try await wait("the sheet that heard") { run.panel?.parts.first?.value == "heard" }
        try await wait("both calls") { (try? String(contentsOf: self.heard, encoding: .utf8))?.split(separator: "\n").count == 2 }
        XCTAssertEqual(Set(try String(contentsOf: heard, encoding: .utf8).split(separator: "\n")), ["weather", "new"])
        XCTAssertTrue(closed.calls.isEmpty)
        XCTAssertEqual(run.spot.events.map(\.name), ["run"])
    }
}
