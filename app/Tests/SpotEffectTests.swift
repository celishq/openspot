import XCTest
@testable import OpenspotCore

@MainActor
final class SpotEffectTests: PanelCase {
    private var client: URL!

    override var stopPause: TimeInterval {
        5
    }

    override func setUp() async throws {
        try await super.setUp()
        client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        listen(CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs))
    }

    private func writeFlow(show: String = "") throws {
        let buttons = ["next", "root", "back", "close", "saved", "pick", "late", "other", "upload", "wrong", "failed", "drop"].map { "button=\($0)\\ntitle=\($0)\\nscope=spot\\n\\n" }.joined()
        try script("flow", toml: "title = 'Flow'\n\n[actions.again]", """
        os='\(client.path)'
        codes='\(path("codes"))'
        in=$(cat)
        route=$(printf '%s\\n' "$in" | \(TestSpot.input("route")))
        case "$1" in
          show) echo "${route:-first}" >> '\(path("routes"))'; \(show) printf '\(buttons)item=a\\ntitle=Page %s\\n\\nitem=b\\ntitle=B\\n\\nitem=c\\ntitle=C\\n' "${route:-first}" ;;
          next) "$os" route push "n${#route}" --title "Next page" ;;
          root) "$os" route back --root ;;
          back) "$os" route back ;;
          close) "$os" route close ;;
          saved) "$os" notify Saved ;;
          pick) "$os" select c ;;
          upload) "$os" notify --id up --action again Uploading ;;
          wrong) "$os" notify --id up --action nothing Uploading ;;
          failed) "$os" notify --failure --id up --action again "Upload failed." ;;
          drop) "$os" notify --remove up ;;
          late) trap '"$os" notify Late; echo "late $?" >> "$codes"; exit 0' TERM; echo up >> "$codes"; sleep 30 & wait ;;
        esac
        echo "$1 $?" >> "$codes"
        """)
    }

    private func openFlow(show: String = "") async throws {
        try writeFlow(show: show)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("flow")
        try await wait("the flow") { self.model.transition.phase == .open && self.titles.first == "Page first" && self.model.runsByID["flow"]?.spot.frameActions.contains { $0.id == "drop" } == true }
    }

    private func press(_ id: String, in spot: String = "flow") throws {
        let run = try XCTUnwrap(model.runsByID[spot])
        run.run(try XCTUnwrap(run.spot.frameActions.first { $0.id == id }), item: nil)
    }

    private func pressed(_ id: String) async throws -> String? {
        let count = log("codes").count { $0.hasPrefix("\(id) ") }
        try press(id)
        try await wait("the end of \(id)") { self.log("codes").count { $0.hasPrefix("\(id) ") } == count + 1 }
        return log("codes").last { $0.hasPrefix("\(id) ") }
    }

    private func call(_ words: [String], input: String = "") async throws -> CommandAnswer {
        let api = try XCTUnwrap(model.runs.api)
        let work = try XCTUnwrap(api.work(for: .test(words), stdin: DataStream(input)))
        return await work()
    }

    func testAToastFromAPressShows() async throws {
        try await openFlow()

        let code = try await pressed("saved")

        XCTAssertEqual(code, "saved 0")
        XCTAssertEqual(host.confirms, ["Saved"])
    }

    func testAToastFromAReadShowsToo() async throws {
        try await openFlow(show: "\"$os\" notify Read;")

        try await wait("the toast") { self.host.confirms == ["Read"] }
    }

    func testARoutePushFromAPressPushesTheRouteAndTheNextMessageCarriesIt() async throws {
        try await openFlow()

        let code = try await pressed("next")

        XCTAssertEqual(code, "next 0")
        try await wait("the pushed page") { self.titles.first == "Page n0" }
        XCTAssertEqual(model.flow.current, FlowSheet(spot: "flow", route: "n0", title: "Next page"))
        XCTAssertEqual(log("routes").last, "n0")
    }

    func testRouteBackRootAndCloseMoveTheFlowAsPopAllAndEscDo() async throws {
        try writeFlow()
        try await openList()
        XCTAssertTrue(model.push(FlowSheet(spot: "flow")))
        try await wait("the flow over the list") { self.model.openSheetID == "flow" && self.titles.first == "Page first" }
        _ = try await pressed("next")
        try await wait("the first page") { self.titles.first == "Page n0" }
        _ = try await pressed("next")
        try await wait("the second page") { self.titles.first == "Page n2" }

        _ = try await pressed("back")
        try await wait("one page back") { self.titles.first == "Page n0" && self.model.flow.current?.route == "n0" }
        _ = try await pressed("next")
        try await wait("the second page again") { self.titles.first == "Page n2" }
        _ = try await pressed("root")
        try await wait("the first sheet of the spot") { self.titles.first == "Page first" && self.model.flow.current == FlowSheet(spot: "flow") }
        _ = try await pressed("next")
        try await wait("a page again") { self.titles.first == "Page n0" }
        _ = try await pressed("close")

        try await wait("the list that pushed the spot") { self.model.openSheetID == "list" && self.titles == ["A"] }
        XCTAssertNil(model.flow.ahead)
    }

    func testRouteCloseOnASpotWithNothingBehindGoesToThePanel() async throws {
        try await openFlow()

        _ = try await pressed("close")

        try await wait("the panel") { self.model.openSheetID == nil }
    }

    func testASpotCannotMoveARouteOfAnotherSpot() async throws {
        try await openList()
        try await openPage()
        try script("mover", toml: "title = 'Mover'", """
        [ "$1" = press ] || exit 0
        '\(client.path)' route back; echo "go $?" >> '\(path("codes"))'
        '\(client.path)' route push x; echo "go $?" >> '\(path("codes"))'
        """)
        await model.reload()
        let mover = try XCTUnwrap(model.runsByID["mover"])

        mover.pressCard()

        try await wait("both moves") { self.log("codes").count == 2 }
        XCTAssertEqual(log("codes"), ["go 0", "go 0"])
        XCTAssertEqual(model.flow.current, FlowSheet(spot: "list", route: "a", title: "A"))
        XCTAssertEqual(titles, ["Detail a"])
    }

    func testARouteMoveFailsInAReadAndMovesNothing() async throws {
        try await openFlow(show: "[ -z \"$route\" ] && { \"$os\" route push elsewhere 2> '\(path("errors"))'; echo \"read $?\" >> \"$codes\"; };")

        try await wait("the read") { self.log("codes").contains("read 1") }

        XCTAssertTrue(log("errors").joined().contains("cannot run in a show"), log("errors").joined())
        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "flow")])
    }

    func testSelectSelectsTheItemAfterTheNextFrame() async throws {
        try await openFlow()
        let run = try XCTUnwrap(model.runsByID["flow"])
        XCTAssertEqual(run.list.selectedItem?.run, "a")

        let code = try await pressed("pick")

        XCTAssertEqual(code, "pick 0")
        try await wait("c selected") { run.list.selectedItem?.run == "c" }
    }

    func testACommandOfACallThatWasStoppedDoesNothingAndExitsZero() async throws {
        try await openFlow()
        let run = try XCTUnwrap(model.runsByID["flow"])
        try press("late")
        try await wait("the call to wait") { self.log("codes").contains("up") }
        let call = try XCTUnwrap(run.calls.first { $0.handler == "late" })

        run.stop(call)

        try await wait("the late toast to end") { self.log("codes").contains("late 0") }
        XCTAssertEqual(host.confirms, [])
    }

    func testThePersonsToastAndRouteActOnTheSheetThatShows() async throws {
        try await openFlow()
        _ = try await pressed("next")
        try await wait("the pushed page") { self.titles.first == "Page n0" }

        let toast = try await call(["notify", "Hello", "there"])
        let back = try await call(["route", "back"])

        XCTAssertEqual(toast.code, 0)
        XCTAssertEqual(back.code, 0)
        XCTAssertEqual(host.confirms, ["Hello there"])
        try await wait("the first sheet") { self.titles.first == "Page first" }
    }

    func testAToastOfWorkStaysAsWork() async throws {
        try await openFlow()

        let toast = try await call(["notify", "--work", "--id", "build", "Building a spot…"])

        XCTAssertEqual(toast.code, 0)
        XCTAssertEqual(host.toasts.map(\.note.kind), [.work])
        XCTAssertEqual(host.toasts.first?.note.words, "Building a spot…")
    }

    func testAFailureOfASpotKeepsItsSpotItsIdAndItsAction() async throws {
        try await openFlow()

        let code = try await pressed("failed")

        XCTAssertEqual(code, "failed 0")
        XCTAssertEqual(host.toasts.map(\.note.kind), [.failure])
        XCTAssertEqual(host.toasts.first?.note.action, "again")
        XCTAssertEqual(model.toasts.queue.map(\.id), [ToastID(spot: "flow", name: .given("up"))])
        XCTAssertEqual(model.toasts.queue.first?.mark, .symbol("exclamationmark.triangle.fill"))

        _ = try await pressed("drop")
        XCTAssertTrue(model.toasts.queue.isEmpty)
    }

    func testANotificationIsWorkOrAFailureNotBoth() async throws {
        try await openFlow()

        let both = try await call(["notify", "--work", "--failure", "Building"])

        XCTAssertEqual(both.code, 2)
        XCTAssertEqual(host.toasts.count, 0)
    }

    func testThePersonsRouteMoveFailsWhenNoSheetShows() async throws {
        try await openFlow()
        model.closeSheet(moving: false)
        try await wait("the panel") { self.model.openSheetID == nil }

        let back = try await call(["route", "back"])

        XCTAssertEqual(back.code, 1)
        XCTAssertEqual(back.errors, "The panel shows no sheet. Open a spot, then run `openspot route back` again.\n")
    }

    func testAToastCarriesItsIdAndActionWithItsSpot() async throws {
        try await openFlow()

        let code = try await pressed("upload")

        XCTAssertEqual(code, "upload 0")
        XCTAssertEqual(host.toasts.map(\.spot), ["flow"])
        XCTAssertEqual(host.toasts.first?.note.id, "up")
        XCTAssertEqual(host.toasts.first?.note.action, "again")
    }

    func testAToastThatNamesAnActionTheSpotLacksFails() async throws {
        try await openFlow()

        let code = try await pressed("wrong")

        XCTAssertEqual(code, "wrong 2")
        XCTAssertEqual(host.toasts.count, 0)
    }

    func testToastRemoveTakesTheToastOfTheSpotAway() async throws {
        try await openFlow()
        _ = try await pressed("upload")
        XCTAssertEqual(model.toasts.queue.map(\.id), [ToastID(spot: "flow", name: .given("up"))])

        let code = try await pressed("drop")

        XCTAssertEqual(code, "drop 0")
        XCTAssertTrue(model.toasts.queue.isEmpty)
    }

    func testAPressOnAToastRunsItsAction() async throws {
        try await openFlow()
        _ = try await pressed("upload")
        let note = try XCTUnwrap(host.toasts.first)

        model.press(note.note, of: note.spot)

        try await wait("the action") { self.log("codes").contains("again 0") }
    }

    func testAClickOnAFailureWithAFixOpensItsLink() async throws {
        let link = try XCTUnwrap(URL(string: "x-apple.systempreferences:com.apple.preference.security"))
        model.toast(.failure("Openspot cannot paste.", fix: .url(link)))

        model.toasts.press(try XCTUnwrap(model.toasts.queue.first).id)

        XCTAssertEqual(host.opened, [link])
    }

    func testANotificationDrawsTheFrameOnStdinWithAHeadThatItsFlagsOverride() async throws {
        try await openFlow()

        let toast = try await call(["notify", "--id", "backup", "--icon", "tray"], input: "frame=\nclass=flex-col\nicon=star\n\ntext=words\nvalue=Backup\n")

        XCTAssertEqual(toast.code, 0)
        XCTAssertEqual(host.toasts.first?.note.id, "backup")
        guard case .view(let tree)? = host.toasts.first?.note.face else { return XCTFail("the notification draws its frame") }
        XCTAssertEqual(tree.children, ["words"])
    }

    func testANotificationDrawsAViewOfItsSpotFromTheFrameOnStdin() async throws {
        try script("cups", toml: "title = 'Cups'\nviews = ['week.swift']\n\n[actions.backup]\ntitle = 'Backup'", """
        printf 'frame=\\nclass=flex-row\\n\\nweek=chart\\nvalue=3\\n' | '\(client.path)' notify --id backup
        echo "$1 $?" >> '\(path("codes"))'
        """)
        await model.reload()

        try XCTUnwrap(model.runsByID["cups"]).pressKey("backup")

        try await wait("the notification") { self.log("codes") == ["backup 0"] }
        guard case .view(let tree)? = host.toasts.first?.note.face else { return XCTFail("the notification draws its frame") }
        XCTAssertEqual(tree.node("chart")?.kind.name, "week")
    }

    func testADryRunIsAReadInWhichACommandThatChangesTheMacFails() async throws {
        try script("water", toml: "title = 'Water'\n\n[actions.reset]\ntitle = 'Reset water'\ndry-run = true\n\n[actions.drink]\ntitle = 'Drink'", """
        in=$(cat)
        '\(client.path)' session back
        echo "$1 $?" >> '\(path("codes"))'
        printf '%s\\n' "$in" | grep -q '^input\\.openspot\\.dry-run=true$' && printf 'frame=\\n\\ntext=plan\\nvalue=Removes 3 glasses\\n'
        exit 0
        """)
        await model.reload()

        let preview = try await call(["spot", "run", "water", "reset", "--dry-run"])
        let refused = try await call(["spot", "run", "water", "drink", "--dry-run"])

        XCTAssertEqual(preview.code, 0, preview.errors)
        XCTAssertTrue(preview.output.contains("value=Removes 3 glasses"), preview.output)
        XCTAssertEqual(log("codes").count, 1)
        XCTAssertNotEqual(log("codes").first, "reset 0")
        XCTAssertEqual(refused.code, 2)
        XCTAssertTrue(refused.errors.contains("has no dry-run"), refused.errors)
    }

    func testAToastTakesADetailAndAnIconFromItsFlags() async throws {
        try await openFlow()

        let toast = try await call(["notify", "--detail", "3 files", "--icon", "tray", "Uploaded"])

        XCTAssertEqual(toast.code, 0)
        XCTAssertEqual(host.toasts.first?.note.face, .message(ToastLines("Uploaded", detail: "3 files"), icon: .symbol("tray")))
    }

    func testANotificationTakesItsTitleItsViewAndItsTimeFromFlags() async throws {
        try await openFlow()

        let titled = try await call(["notify", "--title", "Uploaded", "--timeout", "10m"])
        let drawn = try await call(["notify", "--view", "text=words\nvalue=Backup\n"])
        let wrong = try await call(["notify", "--timeout", "soon", "Uploaded"])
        let twice = try await call(["notify", "--title", "Uploaded", "Again"])

        XCTAssertEqual([titled.code, drawn.code, wrong.code, twice.code], [0, 0, 2, 2])
        XCTAssertEqual(host.toasts.first?.note.words, "Uploaded")
        XCTAssertEqual(host.toasts.first?.note.lasts, 600)
        XCTAssertEqual(model.toasts.queue.map(\.lasts).max(), 600)
        guard case .view(let tree)? = host.toasts.last?.note.face else { return XCTFail("the notification draws its view") }
        XCTAssertEqual(tree.children, ["words"])
        XCTAssertNil(host.toasts.last?.note.lasts)
    }
}
