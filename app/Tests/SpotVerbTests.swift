import XCTest
@testable import OpenspotCore

@MainActor
final class SpotVerbTests: PanelCase {
    private var clock: FakeClock?

    override var runClock: RunClock {
        clock?.value ?? super.runClock
    }

    override var runEnvironment: [String: String] {
        super.runEnvironment.merging(["PATH": "\(folder.appendingPathComponent("tools").path):/usr/bin:/bin"]) { _, new in new }
    }

    override var trash: @Sendable (URL) throws -> Void {
        let trash = trashFolder
        return { url in
            try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent))
        }
    }

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.createDirectory(at: trashFolder, withIntermediateDirectories: true)
        let tools = folder.appendingPathComponent("tools")
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        for (name, body) in [("pbcopy", "cat > '\(folder.path)/clipboard.new' && mv '\(folder.path)/clipboard.new' '\(folder.path)/clipboard'"), ("open", "echo \"$@\" > '\(folder.path)/opened'")] {
            try "#!/bin/sh\n\(body)\n".writeScript(to: tools.appendingPathComponent(name))
        }
        host.app = "/Apps/Openspot.app/Contents/MacOS/Openspot"
        let editor = [
            "#!/bin/sh",
            "case \"$1\" in",
            "  show) printf 'frame=\\nclass=gap-inner\\n\\nfield=describe\\nvariant=multiline\\n\\nbutton=copy\\ntitle=Copy prompt\\nlook=strong\\nshortcut=cmd+return\\nclose=false\\n'",
            "    [ -z \"${OPENSPOT_EDIT_FILE-}\" ] || printf '\\nbutton=editor\\ntitle=Open in editor\\nscope=spot\\n' ;;",
            "  copy) echo \"$OPENSPOT_EDIT|${OPENSPOT_EDIT_FILE-}|${OPENSPOT_EDIT_FAILURE-}\" >> '\(folder.path)/edits' ;;",
            "  editor) open -t \"$OPENSPOT_EDIT_FILE\" ;;",
            "esac"
        ]
        let app = core.appendingPathComponent("openspot.spot")
        try editor.joined(separator: "\n").appending("\n").writeScript(to: app.appendingPathComponent("change.sh"), toml: "title = 'Change'\nedits = 'spots'")
        try actions.writeInline(to: app.appendingPathComponent("actions.js"), toml: actionsToml)
        try icon.writeScript(to: app.appendingPathComponent("icon.sh"), toml: "title = 'Icon'\nicon = 'paintbrush.pointed'\nviews = ['drawer.swift']\nuses = { spots = '' }\n\n[actions.draw]\ninputs.spot = { type = 'text', required = true }\n\n[actions.drop]\ntakes = [\"png\", \"svg\"]\ninputs.file = { type = '[file]', required = true }")
        try "import SwiftUI\n\nstruct SpotView: View {\n    let spot: SpotInput\n\n    var body: some View {\n        Color.clear\n    }\n}\n".write(to: app.appendingPathComponent("drawer.swift"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\necho\n".writeScript(to: core.spotFile("cups"), toml: "title = 'Cups'")
        takeCalls()
    }

    private let actions = """
        const calls = {
          settings: (id, env) => env.app.settings({ at: `spot/${id}` }),
          edit: (id, env) => env.spot.edit(id),
          share: (id, env) => env.spot.share(id),
          delete: (id, env) => env.spot.delete(id),
          "icon.draw": (id, env) => env.spot.run("openspot/icon", "draw", `spot=${id}`),
          "icon.file": (id, env) => env.spot.run("openspot/icon", "file", `spot=${id}`),
        };

        export default {
          ...Object.fromEntries(Object.keys(calls).map((act) => [act, async ({ "openspot.item": item }, env) => { await calls[act](item, env).catch(() => {}) }])),
          hasIcon() {
            return "";
          },
        };

        """

    private let actionsToml = """
        title = 'Card actions'
        icon = 'ellipsis.circle'
        uses = { spots = '' }
        [actions.share]
        title = 'Share'
        shortcut = 'cmd+shift+c'
        offers = ['actions mine, core']
        [actions.settings]
        title = 'Settings'
        shortcut = 'cmd+,'
        close = false
        offers = ['actions']
        [actions.edit]
        title = 'Edit'
        shortcut = 'cmd+e'
        close = false
        offers = ['actions mine, core']
        [actions.icon]
        title = 'Change Icon'
        offers = ['actions']
        [actions."icon.draw"]
        title = 'Draw…'
        close = false
        [actions."icon.file"]
        title = 'Choose File…'
        close = false
        [actions."icon.reset"]
        title = 'Reset Icon'
        close = false
        when = 'hasIcon'
        [actions.delete]
        title = 'Delete'
        destructive = true
        shortcut = 'cmd+backspace'
        close = false
        offers = ['actions mine, away']
        """

    private var icon: String {
        """
        #!/bin/sh
        case "$1" in
          draw) sed -n 's/^input\\.spot=//p' > '\(folder.path)/drawn' ;;
          show) printf 'frame=\\ntitle=Icon\\nclass=grid grid-cols-2 gap-inner\\n\\ndrawer=drawer\\nclass=col-span-2\\ndots=.\\n\\nbutton=clear\\ntitle=Clear\\nclose=false\\n\\nbutton=save\\ntitle=Save\\nshortcut=return\\nlook=strong\\n' ;;
        esac

        """
    }

    private var trashFolder: URL {
        folder.appendingPathComponent("trash", isDirectory: true)
    }

    override func script(_ name: String, toml: String = "", _ body: String = "echo") throws {
        try TestSpot(toml: toml, body: "\(body)").write(to: spots.spotFile(name))
    }

    private func saved(_ name: String) -> String? {
        try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
    }

    private func endRemoval() throws {
        model.toasts.dismiss(try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait }).id)
    }

    private func select(_ id: String) async throws -> SpotsModel.Target {
        try await model.reloadOnPanel()
        model.isShown = true
        let entry = try XCTUnwrap(model.entries.first { $0.id == id })
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == id }))
        return SpotsModel.Target(entry: entry, item: nil)
    }

    func testADestructiveActionThatASpotOffersOnEveryCardIsDestructiveInTheCardsMenu() async throws {
        try script("weather", toml: "title = 'Weather'")
        try script("wipe", toml: "title = 'Wipe'\n[actions.wipe]\ntitle = 'Wipe All'\ndestructive = true\noffers = ['actions']\n[actions.tidy]\ntitle = 'Tidy'\noffers = ['actions']")
        _ = try await select("weather")

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        let rows = try XCTUnwrap(model.menu).rows.flatMap { [$0] + $0.children }
        XCTAssertEqual(rows.filter { $0.title.hasPrefix("Wipe All") || $0.title.hasPrefix("Tidy") }.map(\.isDestructive), [true, false])
    }

    func testTheMenuOfASpotOfThePersonOffersEachActWithItsKey() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        let menu = try XCTUnwrap(model.menu)
        XCTAssertEqual(menu.rows.count, 6)
        let rows = menu.rows.filter { $0.action != nil }
        XCTAssertEqual(rows.map(\.title), ["Share", "Settings", "Edit", "Change Icon", "Delete"])
        XCTAssertEqual(rows.map(\.keyLabel), ["⇧⌘C", "⌘,", "⌘E", "›", "⌘⌫"])
        XCTAssertEqual(rows.first { $0.title == "Change Icon" }?.children.map(\.title), ["Draw…", "Choose File…"])
        XCTAssertEqual(rows.map(\.isDestructive), [false, false, false, false, true])
        XCTAssertEqual(menu.titles, [])
        XCTAssertFalse(menu.rows.contains { $0.title == "Copy prompt for AI" })
    }

    func testTheFooterOfASpotOfThePersonLeavesEditToTheActionsMenu() async throws {
        try script("notes", toml: "title = 'Notes'")

        _ = try await select("notes")
        XCTAssertEqual(model.hint, "⏎ Open   ⌘, Settings   ⌘K Actions")
        XCTAssertTrue(model.handleKey(ActionKey(name: "e", isCommand: true)))
    }

    func testCommandEOpensTheEditSheetOfTheSpotFromItsCardWithItsFileAndOpenInEditor() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")
        let sheet = OwnedSheet.edit.id(of: "weather")

        XCTAssertTrue(model.handleKey(ActionKey(name: "e", isCommand: true)))

        try await wait("the Edit sheet") { model.openSheetID == sheet && model.openParts != nil }
        XCTAssertEqual(model.openEntry?.state.title, "Edit Weather")
        XCTAssertEqual(SpotSheetCard.of(sheet, in: model)?.id, "weather")
        XCTAssertEqual(model.openParts?.parts.map(\.id), ["describe", "copy"])
        XCTAssertEqual(model.hint, "⌘⏎ Copy prompt   ⌘K Actions")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return", isCommand: true)))
        try await wait("the copy") { saved("edits") == "weather|\(spots.spotFile("weather").path)|\n" }

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let row = try XCTUnwrap(model.menu?.rows.firstIndex { $0.title == "Open in editor" })
        model.pressMenu(row: row)
        try await wait("the editor") { saved("opened") == "-t \(spots.spotFile("weather").path)\n" }
    }

    func testEditInTheMenuOpensTheEditSheetWithTheLastFailureOfTheSpot() async throws {
        try script("ping", "echo 'Openspot cannot reach the server.' >&2; exit 1")
        _ = try await select("ping")
        model.tap("ping")
        try await wait("the failure") { model.entries.first { $0.id == "ping" }?.failure != nil }
        model.closeSheet(moving: false)
        model.isShown = true

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        model.pressMenu(row: try XCTUnwrap(model.menu?.rows.firstIndex { $0.title == "Edit" }))
        try await wait("the Edit sheet") { model.openSheetID == OwnedSheet.edit.id(of: "ping") && model.openParts != nil }
        model.pressPart(try XCTUnwrap(model.openParts?.parts.last))

        try await wait("the copy") { saved("edits")?.hasSuffix("|Openspot cannot reach the server.\n") == true }
        XCTAssertTrue(saved("edits")?.hasPrefix("ping|\(spots.spotFile("ping").path)|") == true)
    }

    func testAnInlineHandlerOfTheAppRunsIconThroughABinding() async throws {
        try BuiltClient.copy(to: folder.appendingPathComponent("tools/openspot"))
        let app = core.appendingPathComponent("openspot.spot")
        let real = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("core/openspot.spot/icon.sh")
        try String(contentsOf: real, encoding: .utf8).writeScript(
            to: app.appendingPathComponent("icon.sh"), toml: "title = 'Icon'\nuses = { spots = '' }\n\(TestSpot.sheet)\n[actions.draw]\ninputs.spot = { type = 'text', required = true }"
        )
        let actions = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("core/openspot.spot/actions.js")
        try String(contentsOf: actions, encoding: .utf8).writeInline(to: app.appendingPathComponent("actions.js"), toml: actionsToml + "\n[bindings]\nicon = { spot = 'openspot/icon' }")
        try model.files.config.pin("cups", on: true)
        let target = try await select("cups")
        let draw = try XCTUnwrap(model.runs.byID["openspot/actions"]?.spot.offeredActions.first { $0.action.id == "icon.draw" }?.action)

        model.run(draw, offeredBy: "openspot/actions", on: target)

        try await wait("the sheet of the icon") { model.openSheetID == "openspot/icon" }
    }

    func testEditOnACoreSpotOpensNoEditSheetAndSaysWhyAndASpotOfTheAppHasNone() async throws {
        try model.files.config.pin("cups", on: true)
        _ = try await select("cups")

        XCTAssertTrue(model.act(.edit, on: "cups"))

        XCTAssertEqual(host.notes, ["Cups comes with Openspot, so it cannot be edited. Make a spot of your own with New spot."])
        XCTAssertFalse(model.openEdit(of: try XCTUnwrap(model.entries.first { $0.id == "cups" })))
        XCTAssertNotEqual(model.openSheetID, OwnedSheet.edit.id(of: "cups"))

        let change = try XCTUnwrap(model.entries.first { $0.spot.editsSpots })
        XCTAssertFalse(model.openEdit(of: change))
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == change.id }))
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertFalse(model.menu?.rows.contains { $0.title == "Edit" } ?? false)
    }

    func testAnActionThatASpotOffersShowsInEachCardsMenuAndRunsThatSpotWithTheCardsID() async throws {
        let calls = folder.appendingPathComponent("calls").path
        try script("weather", toml: "title = 'Weather'")
        try "#!/bin/sh\necho \"$1 $(\(TestSpot.input("item")))\" >> '\(calls)'\n".writeScript(to: core.appendingPathComponent("openspot.spot/stars.sh"), toml: "title = 'Stars'\n\n[actions.star]\ntitle = 'Star'\noffers = ['actions']")
        _ = try await select("weather")

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let menu = try XCTUnwrap(model.menu)
        XCTAssertEqual(menu.rows.dropFirst().map(\.title), ["Share", "Settings", "Edit", "Change Icon", "Star", "Delete"])
        XCTAssertEqual(menu.titles, [])
        model.menu?.select(try XCTUnwrap(menu.rows.first { $0.title == "Star" }?.action))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the call of the stars spot") { saved("calls") != nil }
        XCTAssertEqual(saved("calls"), "star weather\n")
    }

    func testASpotOfThePersonPutsItsActionUnderItsNameInEachCardsMenuUntilItsContextMenuIsOff() async throws {
        let calls = folder.appendingPathComponent("calls").path
        try script("weather", toml: "title = 'Weather'")
        try "#!/bin/sh\necho \"$1 $(\(TestSpot.input("item")))\" >> '\(calls)'\n".writeScript(to: spots.spotFile("stars"), toml: "title = 'Stars'\n\n[actions.star]\ntitle = 'Star'\noffers = ['actions']")
        let target = try await select("weather")
        let menu = try XCTUnwrap(model.actionMenu(on: target))

        XCTAssertEqual(menu.rows.suffix(2).map(\.title), ["Star", "Delete"])
        XCTAssertEqual(menu.titles, ["Stars"])
        model.run(try XCTUnwrap(menu.rows.first { $0.title == "Star" }?.action), offeredBy: "stars", on: target)
        try await wait("the call of the stars spot") { saved("calls") == "star weather\n" }

        _ = try model.files.config.change { $0.set(setting: "menu", of: "stars", to: "false") }
        let next = try await select("weather")
        XCTAssertEqual(model.actionMenu(on: next)?.titles, [])
    }

    func testAnActionOfferedOffThePanelShowsOnlyOnASpotThatSearchFindsOffThePanel() async throws {
        try script("weather", toml: "title = 'Weather'")
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/place.sh"), toml: "title = 'Place'\n\n[actions.add]\ntitle = 'Add to panel'\noffers = ['actions off-panel']")
        let titles = { self.model.menu?.rows.map(\.title) ?? [] }
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let onPanel = titles()
        model.closeMenu()
        try await wait("the menu to close") { self.model.menu == nil }

        model.takeOffPanel("weather")
        model.search("Weather")
        try await wait("the search to find weather") { self.model.visible.contains { $0.id == "weather" } }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" }))
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        XCTAssertFalse(onPanel.contains("Add to panel"), "\(onPanel)")
        XCTAssertTrue(titles().contains("Add to panel"), "\(titles())")
    }

    func testStopShowsOnlyOnACardWhoseSpotLeftWorkRunningAndEndsIt() async throws {
        let job = folder.appendingPathComponent("job")
        try script("weather", toml: "title = 'Weather'", "[ -f '\(job.path)' ] || { sh -c 'echo $$ > \"\(job.path).new\"; mv \"\(job.path).new\" \"\(job.path)\"; exec sleep 30' & }\nprintf 'frame=\\ntitle=W\\n'")
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/stop.sh"), toml: "title = 'Stop'\n\n[actions.stop]\ntitle = 'Stop'\noffers = ['actions running']")
        try model.files.config.pin("weather", on: true)
        let titles = { self.model.menu?.rows.map(\.title) ?? [] }
        _ = try await select("weather")
        try XCTUnwrap(model.runs.byID["weather"]).show()
        try await wait("the job of weather") { self.model.runs.hasJob("weather") && FileManager.default.fileExists(atPath: job.path) }
        let pid = try XCTUnwrap(Int32(try String(contentsOf: job, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)))
        defer { kill(pid, SIGKILL) }
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let running = titles()
        model.closeMenu()
        try await wait("the menu to close") { self.model.menu == nil }

        XCTAssertTrue(model.act(.stop, on: "weather"))
        try await wait("the end of the job") { kill(pid, 0) != 0 && !self.model.runs.hasJob("weather") }
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        XCTAssertTrue(running.contains("Stop"), "\(running)")
        XCTAssertFalse(titles().contains("Stop"), "\(titles())")
    }

    func testAnActionOfferedOnThePanelShowsOnlyOnACardOnThePanel() async throws {
        try script("weather", toml: "title = 'Weather'")
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/place.sh"), toml: "title = 'Place'\n\n[actions.remove]\ntitle = 'Remove from Panel'\noffers = ['actions on-panel']")
        let titles = { self.model.menu?.rows.map(\.title) ?? [] }
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let onPanel = titles()
        model.closeMenu()
        try await wait("the menu to close") { self.model.menu == nil }

        model.takeOffPanel("weather")
        model.search("Weather")
        try await wait("the search to find weather") { self.model.visible.contains { $0.id == "weather" } }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" }))
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        XCTAssertTrue(onPanel.contains("Remove from Panel"), "\(onPanel)")
        XCTAssertFalse(titles().contains("Remove from Panel"), "\(titles())")
    }

    func testAnOfferedActionClosesThePanelUnlessItHasCloseFalse() async throws {
        let calls = folder.appendingPathComponent("calls").path
        try script("weather", toml: "title = 'Weather'")
        try "#!/bin/sh\necho \"$1 $(\(TestSpot.input("item")))\" >> '\(calls)'\n".writeScript(to: core.appendingPathComponent("openspot.spot/stars.sh"), toml: "title = 'Stars'\n\n[actions.star]\ntitle = 'Star'\nclose = false\noffers = ['actions']\n[actions.mark]\ntitle = 'Mark'\noffers = ['actions']")
        _ = try await select("weather")

        for title in ["Star", "Mark"] {
            XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
            model.menu?.select(try XCTUnwrap(model.menu?.rows.first { $0.title == title }?.action))
            XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
            try await wait("the call of \(title)") { saved("calls")?.contains(title.lowercased()) == true }
            try await wait("the menu closed") { model.menu == nil }
            XCTAssertEqual(host.dismissals, title == "Star" ? 0 : 1)
        }
    }

    func testAMenuRowThatAnotherSpotRunsKeepsTheMenuUntilItsRunEnds() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try script("weather", toml: "title = 'Weather'")
        try "#!/bin/sh\n[ \"$1\" = star ] && touch '\(gate).run' && while [ ! -f '\(gate)' ]; do sleep 0.01; done; true\n".writeScript(to: core.appendingPathComponent("openspot.spot/stars.sh"), toml: "title = 'Stars'\n\n[actions.star]\ntitle = 'Star'\nclose = false\noffers = ['actions']")
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let row = try XCTUnwrap(model.menu?.rows.first { $0.title == "Star" })
        model.menu?.select(try XCTUnwrap(row.action))

        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the run of the star") { FileManager.default.fileExists(atPath: gate + ".run") }
        XCTAssertNotNil(model.menu)

        try Data().write(to: URL(fileURLWithPath: gate))
        try await wait("the close at the end of the run") { model.menu == nil }
    }

    func testDrawInTheMenuRunsTheDrawOfTheIconSpotWithTheSpotOfTheCard() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let menu = try XCTUnwrap(model.menu)
        model.menu?.select(try XCTUnwrap(menu.shown.first { $0.title == "Change Icon" }?.action))
        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        XCTAssertEqual(model.menu?.selectedRow?.title, "Draw…")

        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the draw") { saved("drawn") == "weather\n" }
    }

    func testTheSheetOfTheIconSpotOpensThoughItHasNoCard() async throws {
        try script("weather", toml: "title = 'Weather'")
        try await model.reloadOnPanel()

        XCTAssertTrue(model.push(FlowSheet(spot: "openspot/icon")))

        XCTAssertEqual(model.openSheetID, "openspot/icon")
    }

    func testFilesAreAskedForOnlyForASpotThatTakesThem() async throws {
        try script("weather", toml: "title = 'Weather'")
        try await model.reloadOnPanel()

        XCTAssertTrue(model.chooseFiles(for: "openspot/icon"))
        XCTAssertFalse(model.chooseFiles(for: "weather"))
        XCTAssertFalse(model.chooseFiles(for: "gone"))
    }

    func testAHookOfAJavaScriptSpotShowsAnActionOnlyOnTheCardsItSaysYesTo() async throws {
        try script("weather", toml: "title = 'Weather'")
        try script("notes", toml: "title = 'Notes'")
        let tools = core.appendingPathComponent("openspot.spot/tools.js")
        try FileManager.default.createDirectory(at: tools.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "export default { isWeather({ \"openspot.item\": item, \"openspot.origin\": origin }) { return item === \"weather\" && origin === \"mine\" }, always() { return true } }\n".writeInline(to: tools, toml: "title = 'Tools'\n\n[actions.star]\ntitle = 'Star'\noffers = ['actions']\nwhen = 'isWeather'\n[actions.mark]\ntitle = 'Mark'\noffers = ['actions']\nwhen = 'always'")
        let titles = { self.model.menu?.rows.map(\.title) ?? [] }

        _ = try await select("notes")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        try await wait("the yes of the second hook on notes") { titles().contains("Mark") }
        let notes = titles()
        model.closeMenu()
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        try await wait("the yes of both hooks on weather") { titles().contains("Mark") && titles().contains("Star") }

        XCTAssertFalse(notes.contains("Star"))
        XCTAssertEqual(Array(titles().suffix(3)), ["Star", "Mark", "Delete"])
    }

    func testASlowHookLeavesTheMenuOpenAtOnceAndItsLateYesJoinsIt() async throws {
        try script("weather", toml: "title = 'Weather'")
        let slow = core.appendingPathComponent("openspot.spot/slow.js")
        try FileManager.default.createDirectory(at: slow.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "export default { late() { const end = Date.now() + 300; while (Date.now() < end) {} return true } }\n".writeInline(to: slow, toml: "title = 'Slow'\n\n[actions.late]\ntitle = 'Late'\noffers = ['actions']\nwhen = 'late'")
        _ = try await select("weather")

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let first = model.menu?.rows.map(\.title) ?? []
        try await wait("the late yes of the slow hook") { model.menu?.rows.contains { $0.title == "Late" } == true }

        XCTAssertFalse(first.isEmpty)
        XCTAssertFalse(first.contains("Late"))
    }

    func testTheSubmenuShowsBesideItsRowUntilBackOrTheMenusClose() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let menu = try XCTUnwrap(model.menu)
        let frame = ActionMenuFrame(item: CGRect(x: 20, y: 120, width: 60, height: 60), menu: menu, bounds: ActionMenuFrame.bounds(under: 80))
        model.placeMenu(frame)
        let parent = try XCTUnwrap(menu.shown.firstIndex { $0.title == "Change Icon" })
        model.menu?.select(try XCTUnwrap(menu.shown[parent].action))

        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        let shown = host.submenus
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        let selected = model.menu?.selectedRow?.title
        XCTAssertTrue(model.handleKey(ActionKey(name: "left")))
        model.pressMenu(row: parent)
        model.closeMenu()

        XCTAssertEqual(shown, [frame.rowRect(parent, of: menu)])
        XCTAssertEqual(selected, "Choose File…")
        XCTAssertEqual(host.submenus, [frame.rowRect(parent, of: menu), nil, frame.rowRect(parent, of: menu), nil])
        XCTAssertEqual(host.submenuHomes, [.panel, .panel])
    }

    func testASubmenuOfTheHubsMenuOpensInTheHubNeverOverTheHiddenPanel() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")
        model.arrange()
        try await wait("the copy shows in the pane", until: { model.hubDock == .inHub })
        model.hub.keep(bounds: CGRect(x: 0, y: 0, width: 1200, height: 800))
        model.pick("weather")
        model.showPickedMenu(at: CGPoint(x: 40, y: 20))
        let menu = try XCTUnwrap(model.menu)
        model.placeMenu(ActionMenuFrame(item: CGRect(x: 40, y: 20, width: 0, height: 30), menu: menu, bounds: CGRect(x: 0, y: 0, width: 1200, height: 800)))
        let parent = try XCTUnwrap(menu.shown.firstIndex { $0.title == "Change Icon" })
        model.menu?.select(try XCTUnwrap(menu.shown[parent].action))

        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))

        XCTAssertEqual(host.submenuHomes, [.hub])
    }

    func testThePanelsMenuThatClosesAsArrangeOpensTheHubNeverShowsInTheHub() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        host.heldEnds = []

        model.arrange()
        model.hubDock = .inHub

        XCTAssertEqual(model.menuSession?.phase, .closing)
        XCTAssertEqual(model.menuSession?.home(whileOpen: model.menuHome), .panel)
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.menuSession)
    }

    func testTheHubsMenuClosesInTheHub() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")
        model.arrange()
        try await wait("the copy shows in the pane", until: { model.hubDock == .inHub })
        model.hub.keep(bounds: CGRect(x: 0, y: 0, width: 1200, height: 800))
        model.pick("weather")
        model.showPickedMenu(at: CGPoint(x: 40, y: 20))
        host.heldEnds = []

        model.closeMenu()
        model.endArranging()

        XCTAssertEqual(model.hubDock, .movingOut)
        XCTAssertEqual(model.menuSession?.phase, .closing)
        XCTAssertEqual(model.menuSession?.home(whileOpen: model.menuHome), .hub)
    }

    func testTheIconSettingOfASpotWinsOverItsHeaderIconUntilItIsRemoved() async throws {
        try script("weather", toml: "title = 'Weather'\nicon = 'cloud'")
        let drawn = folder.appendingPathComponent("drawn.svg").path

        try model.files.config.set(setting: "icon", of: "weather", to: drawn)
        try await model.reloadOnPanel()
        let changed = try XCTUnwrap(model.entries.first { $0.id == "weather" }?.spot)
        try model.files.config.set(setting: "icon", of: "weather", to: nil)
        try await model.reloadOnPanel()
        let back = try XCTUnwrap(model.entries.first { $0.id == "weather" }?.spot)

        XCTAssertEqual([changed.image, changed.headerSymbol], [drawn, nil])
        XCTAssertEqual([back.image, back.headerSymbol], [nil, "cloud"])
    }

    func testEachActOfTheAPIDoesWhatTheCardsRowDidAndANameOfNoCardDoesNothing() async throws {
        try script("weather", toml: "title = 'Weather'")
        try await model.reloadOnPanel()

        XCTAssertTrue(model.openSettings(at: .spotOf("weather")))
        XCTAssertEqual(model.arranging, .hub)
        XCTAssertTrue(model.act(.edit, on: "weather"))
        try await wait("the Edit sheet") { model.openSheetID == OwnedSheet.edit.id(of: "weather") }
        XCTAssertTrue(model.act(.delete, on: "weather"))
        XCTAssertTrue(host.confirms.contains("Moved Weather to the Trash."))
        try endRemoval()
        try await wait("the removal") { !FileManager.default.fileExists(atPath: self.spots.spotFile("weather").path) }
        XCTAssertFalse(model.act(.edit, on: "gone"))
    }

    func testAnOpenStoreDropsASpotThatIsRemovedElsewhere() async throws {
        try script("weather", toml: "title = 'Weather'")
        try await model.reloadOnPanel()
        let store = Store(places: model.files)
        model.hubStore = store
        await store.read()
        XCTAssertTrue(store.cards.contains { $0.id == "weather" })

        XCTAssertTrue(model.act(.delete, on: "weather"))
        try endRemoval()

        try await wait("the Store drops Weather") { !store.cards.contains { $0.id == "weather" } }
    }

    func testAnOpenStoreShowsTheBuiltInSpotThatARemovedCopyLeavesBehind() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("confetti.spot/confetti.sh"), toml: "title = 'Confetti'")
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("confetti.spot/confetti.sh"), toml: "title = 'Confetti'")
        try await model.reloadOnPanel()
        let store = Store(places: model.files)
        model.hubStore = store
        await store.read()
        let before = try XCTUnwrap(store.cards.first { $0.id == "confetti" }).copy

        XCTAssertTrue(model.act(.delete, on: "confetti"))
        try endRemoval()

        try await wait("the Store marks Confetti anew") { store.cards.first { $0.id == "confetti" }?.copy != before }
    }

    func testTheSecretOfARemovedSpotGoesWithIt() async throws {
        try script("weather", toml: "title = 'Weather'\n\n[settings]\ntoken = { type = 'secret' }")
        try script("clock", toml: "title = 'Clock'\n\n[settings]\ntoken = { type = 'secret' }")
        try model.files.secrets.keep("weather-secret", key: "token", of: "weather")
        try model.files.secrets.keep("clock-secret", key: "token", of: "clock")
        try await model.reloadOnPanel()

        XCTAssertTrue(model.act(.delete, on: "weather"))
        XCTAssertEqual(try SecretStore(file: model.files.secrets.file).read().keys.sorted(), ["clock", "weather"])
        try endRemoval()

        try await wait("the secret goes") { (try? SecretStore(file: self.model.files.secrets.file).read()) == ["clock": ["token": "clock-secret"]] }
    }

    func testTheFormOfASecretKeepsItInTheStoreNotTheConfigAndRefusesAShortOne() async throws {
        try script("weather", toml: "title = 'Weather'\n\n[settings]\ntoken = { type = 'secret' }")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()

        XCTAssertTrue(model.changeSetting("token", of: "weather"))
        let field = model.form?.draft.form.fields.first
        model.setFormValue("1234567", for: "token")
        model.submitForm()
        let short = host.notes.last
        let kept = try SecretStore(file: model.files.secrets.file).read()
        model.setFormValue("12345678", for: "token")
        model.submitForm()
        try await wait("the kept secret") { model.form == nil }

        XCTAssertEqual(field?.type, .secret)
        XCTAssertEqual(short, "Openspot didn't keep this secret, because it is shorter than 8 characters. Type the whole value.")
        XCTAssertEqual(kept, [:])
        XCTAssertNil(model.form)
        XCTAssertEqual(try SecretStore(file: model.files.secrets.file).read(), ["weather": ["token": "12345678"]])
        XCTAssertFalse((try? String(contentsOf: model.files.config.url, encoding: .utf8))?.contains("12345678") ?? false)
    }

    func testARightOrForceClickOnACardOpensItsMenuAndTheClickThatEndsItRunsNothing() async throws {
        try script("weather", toml: "title = 'Weather'")
        try script("clock", toml: "title = 'Clock'")
        try await model.reloadOnPanel()
        model.isShown = true
        let index = try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" })
        let card = try XCTUnwrap(model.placements.first { $0.index == index }).rect

        let origin = SpotTokens.panelOrigin()
        model.openMenu(at: CGPoint(x: origin.x + card.midX, y: origin.y + card.midY))
        model.tap("weather")

        XCTAssertEqual(model.selectedEntry?.id, "weather")
        XCTAssertEqual(model.menuTarget?.entry.id, "weather")
        XCTAssertEqual(model.menu?.selectedRow?.title, model.menu?.rows.first?.title)
    }

    func testTheMenuOpensSmallAndGrowsOnTheNextTurn() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        XCTAssertEqual(model.menuSession?.phase, .opening)
        try await wait("the growth") { model.menuSession?.phase != .opening }
        XCTAssertEqual(host.motions.last, .grow(isOpen: true))
        XCTAssertEqual(model.menuSession?.phase, .settled)
        let open = model.menu
        host.heldEnds = []
        model.closeMenu()
        XCTAssertNil(model.menu)
        XCTAssertEqual(model.menuSession?.menu, open)
        XCTAssertEqual(model.menuSession?.phase, .closing)
        XCTAssertEqual(host.motions.last, .grow(isOpen: false))
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.menuSession)
    }

    func testPointingAtAMenuRowSelectsIt() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        model.point(at: .menuRow(2))

        XCTAssertEqual(model.menu?.selected, 2)
        XCTAssertNotNil(model.menu)
    }

    func testADragOfAForceClickHighlightsTheRowUnderItAndItsReleaseRunsThatRow() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let menu = try XCTUnwrap(model.menu)
        let frame = ActionMenuFrame(item: CGRect(x: 90, y: 166, width: 64, height: 64), menu: menu, bounds: CGRect(x: 16, y: 166, width: 437, height: 500))
        model.placeMenu(frame)
        let row = { (index: Int) in CGPoint(x: frame.rect.midX, y: frame.rowRect(index, of: menu).midY) }

        model.dragMenu(to: row(1))
        XCTAssertEqual(model.menu?.selected, 1)
        model.releaseMenu(at: CGPoint(x: frame.rect.maxX + 40, y: row(1).y))
        XCTAssertNotNil(model.menu)

        model.dragMenu(to: row(2))
        model.releaseMenu(at: row(2))
        try await wait("the close at the end of the row's run") { model.menu == nil }
    }

    func testPointingAtACardSelectsItUnlessAMenuIsOpenOrThePanelIsEditedByAHeldKey() async throws {
        try script("weather", toml: "title = 'Weather'")
        try script("clock", toml: "title = 'Clock'")
        _ = try await select("weather")

        let middle = { (id: String) in
            let index = try XCTUnwrap(self.model.visible.firstIndex { $0.id == id })
            let rect = try XCTUnwrap(self.model.placements.first { $0.index == index }).rect
            return CGPoint(x: rect.midX, y: rect.midY)
        }

        model.point(at: .panel(try middle("clock")))
        XCTAssertEqual(model.selectedEntry?.id, "clock")

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        model.point(at: .panel(try middle("weather")))
        XCTAssertEqual(model.selectedEntry?.id, "clock")
        model.closeMenu()

        model.holdCommand(true)
        model.point(at: .panel(try middle("weather")))
        XCTAssertEqual(model.arranging, .quick)
        XCTAssertEqual(model.selectedEntry?.id, "clock")
        XCTAssertEqual(model.pointedCard, "weather")
        model.point(at: .panel(nil))
        XCTAssertNil(model.pointedCard)
        model.holdCommand(false)

        model.arrange()
        model.point(at: .panel(try middle("weather")))
        XCTAssertEqual(model.selectedEntry?.id, "weather")
    }

    func testAPointBetweenCardsPointsAtNoCard() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")
        let rect = try XCTUnwrap(model.placements.first).rect

        model.point(at: .panel(CGPoint(x: rect.maxX + SpotTokens.columnGap / 2, y: rect.midY)))

        XCTAssertNil(model.pointedCard)
    }

    func testOpeningTheMenuDimsEachOtherCardOnceItGrows() async throws {
        try script("weather", toml: "title = 'Weather'")
        try script("clock", toml: "title = 'Clock'")
        try script("notes", toml: "title = 'Notes'")
        _ = try await select("weather")
        let weather = try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" })
        let others = model.placements.map(\.index).filter { $0 != weather }
        XCTAssertGreaterThanOrEqual(others.count, 2)
        XCTAssertEqual(model.panelShade, PanelShade())

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        XCTAssertFalse(model.panelShade.isOn)
        XCTAssertEqual(model.focus(ofCard: weather), .none)
        XCTAssertFalse(model.panelShade.dims(others[0]))
        let origin = SpotTokens.panelOrigin(scrollOffset: 0)
        let card = try XCTUnwrap(model.placements.first { $0.index == weather }).rect.offsetBy(dx: origin.x, dy: origin.y)
        let rest = card.insetBy(dx: -card.width * (MotionTokens.focusedScale - 1) / 2, dy: -card.height * (MotionTokens.focusedScale - 1) / 2)
        let placed = try XCTUnwrap(model.menuCard)
        XCTAssertEqual(placed.minX, rest.minX, accuracy: 1e-9)
        XCTAssertEqual(placed.maxY, rest.maxY, accuracy: 1e-9)
        try await wait("the grown menu") { model.menuSession?.isGrown == true }
        XCTAssertEqual(model.focus(ofCard: weather), .focused)
        XCTAssertEqual(others.filter { model.focus(ofCard: $0) != .none }, [])
        XCTAssertTrue(model.panelShade.isOn)
        XCTAssertEqual(others.filter { model.panelShade.dims($0) }, others)
        XCTAssertFalse(model.panelShade.dims(weather))
        XCTAssertTrue(model.panelShade.coversField)
        XCTAssertFalse(model.dimsField)
        XCTAssertFalse(PanelShade(over: model.placements, leaving: model.visible.count, isOn: true).coversField)
        nonisolated(unsafe) var moved = false
        withObservationTracking { _ = model.panelShade } onChange: { moved = true }
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertFalse(moved)

        host.heldEnds = []
        model.closeMenu()

        XCTAssertFalse(model.panelShade.isOn)
        XCTAssertFalse(model.panelShade.dims(others[0]))
        for end in host.heldEnds ?? [] { end() }
        XCTAssertEqual(model.panelShade, PanelShade())
        XCTAssertEqual(model.focus(ofCard: weather), .none)
    }

    func testAPanelThatChangesUnderAnOpenMenuDimsItsNewCards() async throws {
        try script("weather", toml: "title = 'Weather'")
        try script("clock", toml: "title = 'Clock'")
        _ = try await select("weather")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        try await wait("the grown menu") { model.menuSession?.isGrown == true }
        let before = model.panelShade

        try script("alarm", toml: "title = 'Alarm'")
        try await model.reloadOnPanel()

        let weather = try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" })
        XCTAssertEqual(model.selection.card, weather)
        XCTAssertNotEqual(model.panelShade, before)
        XCTAssertTrue(model.panelShade.isOn)
        let others = model.placements.map(\.index).filter { $0 != weather }
        XCTAssertEqual(others.filter { model.panelShade.dims($0) }, others)
        XCTAssertFalse(model.panelShade.dims(weather))
    }

    func testCopyPromptForAICopiesTheFileTheLastFailureAndTheStatsOfTheSpot() async throws {
        try script("ping", "echo 'Openspot cannot reach the server.' >&2; exit 1")
        let target = try await select("ping")
        model.tap("ping")
        try await wait("the failure") { model.entries.first { $0.id == "ping" }?.failure != nil }

        _ = target
        XCTAssertTrue(model.act(.prompt, on: "ping"))
        try await wait("the toast") { host.confirms.last == SpotPrompt.copied }

        let prompt = try XCTUnwrap(saved("clipboard"))
        XCTAssertTrue(prompt.contains(spots.spotFile("ping").path))
        XCTAssertTrue(prompt.contains("Make every call pass"))
        XCTAssertTrue(prompt.contains("What Openspot counted of this spot"))
        XCTAssertFalse(prompt.contains("Ask me what to change"))
        XCTAssertTrue(prompt.contains("Openspot cannot reach the server."))
    }

    func testDeleteAsksNothingKeepsThePanelAndCommandZLeavesTheSpotInTheTrash() async throws {
        try script("weather", toml: "title = 'Weather'")
        _ = try await select("weather")

        XCTAssertTrue(model.handleKey(ActionKey(name: "backspace", isCommand: true)))
        try await wait("the delete and its toast") { !model.entries.contains { $0.id == "weather" } && !host.confirms.isEmpty }

        XCTAssertNil(model.menu)
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(host.confirms.last, "Moved Weather to the Trash.")

        XCTAssertFalse(model.handleKey(ActionKey(name: "z", isCommand: true)))
        try endRemoval()
        try await wait("the removal") { !FileManager.default.fileExists(atPath: self.spots.spotFile("weather").path) }
    }

    func testAnUndoOfARemovalBringsTheSpotBackWithItsSecret() async throws {
        try script("weather", toml: "title = 'Weather'\n\n[settings]\ntoken = { type = 'secret' }")
        try model.files.secrets.keep("weather-secret", key: "token", of: "weather")
        _ = try await select("weather")

        XCTAssertTrue(model.handleKey(ActionKey(name: "backspace", isCommand: true)))

        try await wait("the spot leaves") { !model.entries.contains { $0.id == "weather" } }
        let toast = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        XCTAssertEqual(toast.note.words, "Moved Weather to the Trash.")
        XCTAssertEqual(toast.mark, .countdown)
        model.toasts.press(toast.id)

        XCTAssertTrue(model.entries.contains { $0.id == "weather" })
        await model.reload()
        XCTAssertTrue(model.entries.contains { $0.id == "weather" })
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.spotFile("weather").path))
        XCTAssertEqual(try SecretStore(file: model.files.secrets.file).read(), ["weather": ["token": "weather-secret"]])
    }

    func testACardOfAFileThatDoesNotLoadIsThePersonsAndCanBeDeleted() async throws {
        try script("broken", toml: "size = 'huge'")
        _ = try await select("broken")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertEqual(model.menu?.rows.filter { $0.action != nil }.map(\.title), ["Share", "Settings", "Edit", "Change Icon", "Delete"])
        model.closeMenu()

        XCTAssertTrue(model.handleKey(ActionKey(name: "backspace", isCommand: true)))
        try await wait("the delete") { !model.entries.contains { $0.id == "broken" } }
        try endRemoval()

        try await wait("the Trash") { FileManager.default.fileExists(atPath: self.trashFolder.appendingPathComponent("broken.spot").path) }
    }

    private func call(_ arguments: [String]) async throws -> CommandAnswer {
        let api = try XCTUnwrap(model.runs.api)
        let request = CommandRequest(arguments: arguments, folder: folder.path)
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request))
        return await work()
    }

    private func friends(_ toml: String = "title = 'Clock'") throws {
        try "#!/bin/sh\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: toml)
        try keepStore()
        relaunch()
        takeCalls()
    }

    func testTheReviewOfASpotOfAStoreLeavesThePanelToTheStore() async throws {
        try friends()
        try await model.reloadOnPanel()

        let isReviewed = await model.review(spot: "clock")

        XCTAssertFalse(isReviewed)
        XCTAssertNil(model.reviewed)
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock.spot").path))
    }

    func testARunFromTheCommandEndsAtTheLimitOfTheRunsClock() async throws {
        let clock = FakeClock()
        self.clock = clock
        try "#!/bin/sh\nexec sleep 30\n".writeScript(to: spots.spotFile("slow"), toml: "title = 'Slow'")
        relaunch()
        takeCalls()
        let run = Task { try await call(["spot", "run", "slow"]) }
        try await wait("the limit of the run") { clock.hasTimer(dueIn: 10) }

        clock.advance(by: 10)

        let answer = try await run.value
        XCTAssertEqual(answer.code, 124)
        XCTAssertEqual(answer.errors, "Slow took too long, so Openspot stopped it.\n")
    }

    func testRemoveMovesAnInstalledSpotToTheTrashAndAReinstallGetsItsDataBack() async throws {
        clock = FakeClock()
        let body = "#!/bin/sh\nif [ -f \"$OPENSPOT_DATA/kept\" ]; then t=kept; else : > \"$OPENSPOT_DATA/kept\"; t=new; fi\nprintf 'item=a\\ntitle=%s\\n' \"$t\"\n"
        try body.writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        try keepStore()
        relaunch()
        takeCalls()
        let installed = try await call(["store", "get", "clock"])
        XCTAssertEqual(installed.code, 0, installed.errors)
        let first = try await call(["spot", "run", "clock"])
        XCTAssertEqual(first.code, 0, first.errors)
        XCTAssertTrue(first.output.contains("title=new"), first.output)
        try await model.reloadOnPanel()

        XCTAssertTrue(model.act(.delete, on: "clock"))
        try endRemoval()

        try await wait("the Trash") { FileManager.default.fileExists(atPath: self.trashFolder.appendingPathComponent("clock.spot/clock.sh").path) }
        XCTAssertEqual(try model.files.lock.entries().map(\.paths), [])
        let again = try await call(["store", "get", "clock"])
        XCTAssertEqual(again.code, 0, again.errors)
        let second = try await call(["spot", "run", "clock"])
        XCTAssertEqual(second.code, 0, second.errors)
        XCTAssertTrue(second.output.contains("title=kept"), second.output)
    }

    func testASpotThatACallWritesIsOnThePanelWhenTheCallAnswers() async throws {
        try await model.reloadOnPanel()

        let answer = try await call(["spot", "new", "coffee"])

        XCTAssertEqual(answer.code, 0)
        XCTAssertTrue(model.entries.contains { $0.id == "coffee" })
    }

    func testACallRunsALooseScriptThatItMovesIntoASpotFolder() async throws {
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try "#!/bin/sh\necho brewed\n".writeScript(to: spots.appendingPathComponent("coffee.sh"), toml: "title = 'Coffee'")

        let answer = try await call(["spot", "run", "coffee"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.spotFile("coffee").path))
    }
}
