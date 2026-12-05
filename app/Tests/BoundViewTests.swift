import XCTest
@testable import OpenspotCore

@MainActor
final class BoundViewTests: PanelCase {
    private var client: URL!

    override func setUp() async throws {
        try await super.setUp()
        client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try FileManager.default.createDirectory(at: client.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot"), to: client)
        takeCalls()
        try script("picker", toml: "title = 'Picker'\nplaces = ['panel', 'window']\n[actions.pick]\noutputs.until = 'text'", """
        case "$1" in
          show) printf 'text=s\\ntitle=Show\\n' ;;
          pick) printf 'frame=\\n\\ntext=morning\\ntitle=Morning\\n\\ntext=evening\\ntitle=Evening\\n' ;;
          press) printf 'out=\\nuntil=%s\\n' "$(sed -n 's/^input.openspot.item=//p')" ;;
        esac
        """)
        try script("asker", toml: "title = 'Asker'\n[bindings]\npicker = { spot = 'picker' }", """
        case "$1" in
          show) printf 'text=x\\ntitle=Asker\\n' ;;
          *) '\(client.path)' run picker.pick --out until > '\(path("out"))' 2> '\(path("errors"))'; echo $? >> '\(path("done"))' ;;
        esac
        """)
        await model.reload()
    }

    private func path(_ name: String) -> String {
        folder.appendingPathComponent(name).path
    }

    private func log(_ name: String) -> [String] {
        ((try? String(contentsOfFile: path(name), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    private func runPick() async throws {
        try XCTUnwrap(model.sheets["asker"]).pressCard()
        try await wait("the pushed view of the action") { self.model.transition.phase == .open && self.titles == ["Morning", "Evening"] }
    }

    func testAnActionThatAnswersWithAViewPushesItAndTheRunEndsWithTheValuesOfAPressInIt() async throws {
        try await runPick()

        XCTAssertEqual(model.openSheetID, "picker")
        model.sheets["picker"]?.list.select(run: "evening")
        model.runSelectedItem()

        try await wait("the end of the run") { self.log("done").count == 1 }
        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(log("out"), ["evening"])
        try await wait("the pushed view gone") { self.model.openSheetID != "picker" }
    }

    func testAViewThatAsksEndsTheRunWithItsSendAndTheNextRunAnswersOut() async throws {
        try script("dial", toml: "title = 'Dial'\nviews = ['dial.swift']\n[actions.pick]\noutputs.until = 'text'\n[actions.time]\noutputs.until = 'text'", """
        case "$1" in
          show) printf 'text=s\\ntitle=Show\\n' ;;
          pick) printf 'frame=\\n\\ndial=time\\nvalue=morning\\n' ;;
          time) printf 'out=\\nuntil=%s\\n' "$(sed -n 's/^input.openspot.value=//p')" ;;
        esac
        """)
        try "import SwiftUI\n".write(to: spots.spotFile("dial").deletingLastPathComponent().appendingPathComponent("dial.swift"), atomically: true, encoding: .utf8)
        try script("asker", toml: "title = 'Asker'\n[bindings]\ndial = { spot = 'dial' }", """
        case "$1" in
          show) printf 'text=x\\ntitle=Asker\\n' ;;
          *) '\(client.path)' run dial.pick --out until > '\(path("out"))' 2> '\(path("errors"))'; echo $? >> '\(path("done"))' ;;
        esac
        """)
        await model.reload()
        try XCTUnwrap(model.sheets["asker"]).pressCard()
        try await wait("the pushed view") { self.model.transition.phase == .open && self.model.openSheet?.panel?.tree.node("time")?.part != nil }

        model.setPart(try XCTUnwrap(model.openSheet?.panel?.tree.node("time")?.part), to: "evening")

        try await wait("the end of the run") { self.log("done").count == 1 }
        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(log("out"), ["evening"])
        try await wait("the pushed view gone") { self.model.openSheetID != "dial" }
    }

    func testARunFromAnOpenSheetIsAStepOfItsFlowAndBackEndsItWithExit4() async throws {
        model.isShown = true
        model.panelWillShow()
        model.press("asker")
        try await wait("the asker") { self.model.transition.phase == .open && self.model.openSheetID == "asker" }

        try await runPick()

        XCTAssertEqual(model.flow.pages.map(\.spot), ["asker", "picker"])
        XCTAssertTrue(model.handleKey(escape))
        try await wait("the end of the run") { self.log("done").count == 1 }
        XCTAssertEqual(log("done"), ["4"])
        try await wait("the asker again") { self.model.flow.current?.spot == "asker" }
    }

    func testClosingThePushedViewCancelsTheRunWithExit4() async throws {
        try await runPick()

        XCTAssertTrue(model.handleKey(toPanel))

        try await wait("the end of the run") { self.log("done").count == 1 }
        XCTAssertEqual(log("done"), ["4"])
        XCTAssertEqual(log("out"), [])
    }

    func testThePushedViewTakesTheTitleOfItsRootAndARouteInItShowsItsPage() async throws {
        try script("days", toml: "title = 'Days'\npages = ['date']\n[actions.pick]\noutputs.until = 'text'", """
        in=$(cat)
        route=$(printf '%s\\n' "$in" | sed -n 's/^input.openspot.route=//p')
        case "$1:$route" in
          show:date) printf 'text=monday\\ntitle=Monday\\n' ;;
          show:*) printf 'text=s\\ntitle=Show\\n' ;;
          pick:*) printf 'frame=\\ntitle=For the tab\\n\\ntext=morning\\ntitle=Morning\\n\\ntext=pick\\ntitle=Pick Date\\nroute=date\\n' ;;
          press:*) printf 'out=\\nuntil=%s\\n' "$(printf '%s\\n' "$in" | sed -n 's/^input.openspot.item=//p')" ;;
        esac
        """)
        try script("dater", toml: "title = 'Dater'\n[bindings]\ndays = { spot = 'days' }", """
        case "$1" in
          show) printf 'text=x\\ntitle=Dater\\n' ;;
          *) '\(client.path)' run days.pick --out until > '\(path("out"))' 2> '\(path("errors"))'; echo $? >> '\(path("done"))' ;;
        esac
        """)
        await model.reload()
        try XCTUnwrap(model.sheets["dater"]).pressCard()
        try await wait("the pushed view") { self.model.transition.phase == .open && self.titles == ["Morning", "Pick Date"] }

        XCTAssertEqual(model.flow.current?.title, "For the tab")
        model.sheets["days"]?.list.select(run: "pick")
        model.runSelectedItem()

        try await wait("the page of the route") { self.titles == ["Monday"] }
        model.sheets["days"]?.list.select(run: "monday")
        model.runSelectedItem()
        try await wait("the end of the run") { self.log("done").count == 1 }
        XCTAssertEqual(log("out"), ["monday"])
    }

    func testEachCallOfAViewThatAnswersARunNamesTheSpotItAnswersFor() async throws {
        try script("picker", toml: "title = 'Picker'\n[on]\n\"openspot.sheet.open\" = true\n\"openspot.sheet.text\" = true\n[actions.pick]\noutputs.until = 'text'", """
        in=$(cat)
        printf '%s\\n' "$1 $(printf '%s\\n' "$in" | sed -n 's/^input.openspot.for=//p')" >> '\(path("calls"))'
        case "$1" in
          pick|openspot.sheet.text) printf 'frame=\\n\\ntext=morning\\ntitle=Morning\\n\\ntext=evening\\ntitle=Evening\\n' ;;
          show) printf 'text=s\\ntitle=Show\\n' ;;
          press) printf 'out=\\nuntil=%s\\n' "$(printf '%s\\n' "$in" | sed -n 's/^input.openspot.item=//p')" ;;
        esac
        """)
        await model.reload()
        try await runPick()
        let picker = try XCTUnwrap(model.sheets["picker"])
        picker.search("mor")
        try await wait("the typed text") { self.log("calls").contains { $0.hasPrefix("openspot.sheet.text") } }
        picker.list.select(run: "morning")
        model.runSelectedItem()
        try await wait("the end of the run") { self.log("done").count == 1 }

        XCTAssertEqual(log("calls").filter { !$0.hasPrefix("show") }, ["pick ", "openspot.sheet.text asker", "press asker"])
    }

    private func runPickInAWindow() async throws -> SpotRun {
        _ = try model.files.config.change { $0.arrangement.set(isWindow: true, of: "picker") }
        await model.reload()
        let picker = try XCTUnwrap(model.sheets["picker"])
        try XCTUnwrap(model.sheets["asker"]).pressCard()
        try await wait("the view in the window") { self.host.windows == ["picker"] && picker.list.all.map(\.title) == ["Morning", "Evening"] }
        return picker
    }

    func testAPushedViewOfASpotPlacedInAWindowOpensTheWindowAndClosesItWhenAPressInItGivesValues() async throws {
        let picker = try await runPickInAWindow()

        picker.pick(try XCTUnwrap(picker.list.all.first { $0.run == "evening" }))

        try await wait("the end of the run") { self.log("done").count == 1 }
        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(log("out"), ["evening"])
        try await wait("the window closed") { !self.model.runs.floating.contains("picker") }
    }

    func testClosingTheWindowOfAPushedViewCancelsTheRunWithExit4() async throws {
        _ = try await runPickInAWindow()

        model.land("picker")

        try await wait("the end of the run") { self.log("done").count == 1 }
        XCTAssertEqual(log("done"), ["4"])
        XCTAssertEqual(log("out"), [])
    }
}
