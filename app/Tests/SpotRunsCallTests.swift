import XCTest
@testable import OpenspotCore

@MainActor
final class SpotRunsCallTests: SpotRunsCase {
    func testAReadAtThePanelThatTakesTooLongMarksItsCardAndTellsNoOne() async throws {
        runs = SpotRuns(showLimit: 0.3)
        try script(toml: "[on]\n\"openspot.panel.open\" = true", "sleep 30")
        let sheet = try sheet()
        var failures: [String] = []
        sheet.onReport = { if case .toast(let note) = $0, note.kind == .failure, note.fix == nil { failures.append(note.words) } }

        sheet.show()

        try await wait("the time limit") { sheet.failure != nil }
        XCTAssertEqual(sheet.failure, "Script took too long, so Openspot stopped it.")
        XCTAssertEqual(failures, [])
    }

    func testAnActThatEndsItsCallKeepsWorkingPastItsLimitAndThePanelCloseAndUpdatesItsCard() async throws {
        runs = SpotRuns(runLimit: 0.5, clock: clock.value, stopPause: 0.2, cache: SpotCache(folder: folder.appendingPathComponent("cache")))
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) printf 'out=\\n\\n---\\nend=\\n---\\n'; \(untilRelease); printf 'frame=\\ntitle=1\\n\\nitem=b\\ntitle=B\\n---\\n'; touch '\(path("done"))' ;;
        esac
        """)
        let sheet = try sheet()
        runs.panelOpened()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }
        var answer: CallAnswer?

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem)) { answer = $0 }
        try await wait("the end of the call") { answer != nil && sheet.calls.isEmpty }
        runs.panelClosed()
        clock.advance(by: 1)
        openGate()

        try await wait("the work after the call") { self.exists("done") && sheet.reading.value?.title == "B" }
        XCTAssertNil(sheet.failure)
        try await allEnded()
    }

    func testALateFrameOfAnOlderRunOfAnActionLeavesWhatANewerRunShows() async throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", """
        case "$1" in
          go)
            if [ -f '\(path("first"))' ]; then printf 'item=new\\ntitle=New\\n'; exit 0; fi
            touch '\(path("first"))'
            printf 'out=\\n\\n---\\nend=\\n---\\n'
            \(untilRelease)
            printf 'item=old\\ntitle=Old\\n---\\n' ;;
        esac
        """)
        let sheet = try sheet()
        var records: [CallLog.Record] = []
        runs.onCall = { records.append($0) }
        let go = CommandAction(id: "go", title: "Go", scope: .spot)
        sheet.run(go, item: nil)
        try await wait("the end of the first call") { self.exists("first") && sheet.calls.isEmpty }
        sheet.run(go, item: nil)
        try await wait("the newer picture") { sheet.list.shown.map(\.run) == ["new"] }

        openGate()

        try await wait("the late frame") { records.contains { $0.frames.contains { $0.contains("item=old") } } }
        XCTAssertEqual(sheet.list.shown.map(\.run), ["new"])
    }

    func testARunThatPrintsAfterItsEndLogsItsCallOnceAndThenOnlyWhatCameAfter() async throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", "printf 'out=\\n\\n---\\nend=\\n---\\n'\n\(untilRelease)\nprintf 'frame=\\ntitle=Later\\n---\\n'")
        let sheet = try sheet()
        var records: [CallLog.Record] = []
        runs.onCall = { records.append($0) }
        sheet.run(CommandAction(id: "go", title: "Go", scope: .spot), item: nil)
        try await wait("the end of the call") { sheet.calls.isEmpty && records.count == 1 }

        openGate()

        try await wait("the record of the exit") { records.contains { $0.frames.contains { $0.contains("Later") } } }
        XCTAssertEqual(records.count, 2)
        XCTAssertEqual(records.filter { $0.frames.contains { $0.contains("out=") } }.count, 1)
    }

    func testAReadHasTenSecondsAndAnyOtherRunSixty() async throws {
        XCTAssertEqual(SpotRuns().showLimit, 10)
        XCTAssertEqual(SpotRuns().runLimit, 60)
        runs = SpotRuns(showLimit: 1.5)
        try script(toml: "", """
        case "$1" in
          show) [ -f '\(path("slow"))' ] && sleep 30; touch '\(path("slow"))'; printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) \(TestSpot.input("item")) > '\(path("item"))'; \(untilRelease); touch '\(path("done"))' ;;
        esac
        """)
        let sheet = try sheet()
        var failures: [String] = []
        sheet.onReport = { if case .toast(let note) = $0, note.kind == .failure, note.fix == nil { failures.append(note.words) } }
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the work on the item") { self.log().contains("press") && (try? String(contentsOfFile: self.path("item"), encoding: .utf8)) == "a\n" }

        sheet.show(need: .change)
        try await wait("the time limit") { !failures.isEmpty }
        XCTAssertEqual(failures, ["Script took too long, so Openspot stopped it."])
        XCTAssertEqual(sheet.list.shown.count, 1)
        XCTAssertEqual(sheet.reading.value?.title, "A")
        XCTAssertTrue(sheet.reading.isStale)

        XCTAssertFalse(sheet.calls.isEmpty)
        openGate()
        try await wait("the end of the work") { self.exists("done") }
    }

    func testAFailedTimerReadKeepsTheValueAndDimsWithNoToast() async throws {
        menuBar.insert("script")
        try script(toml: "[on]\nevery = 5", """
        [ -f '\(path("second"))' ] && exit 1
        touch '\(path("second"))'
        printf 'frame=\\nclass=gap-inner\\n\\ntext=m\\nclass=menubar:flex\\nvalue=3\\n'
        """)
        let sheet = try sheet()
        var failures: [String] = []
        sheet.onReport = { if case .toast(let note) = $0, note.kind == .failure, note.fix == nil { failures.append(note.words) } }
        try await wait("the value") { sheet.reading.value?.title == "3" && sheet.calls.isEmpty }
        XCTAssertFalse(sheet.reading.isStale)
        XCTAssertEqual(runs.menuBarMarks.first?.mark.isStale, false)

        time += 5
        runs.raise(.clock)

        try await wait("the dim") { sheet.reading.isStale }
        XCTAssertEqual(sheet.reading.value?.title, "3")
        XCTAssertEqual(runs.menuBarMarks.first?.mark.isStale, true)
        XCTAssertEqual(failures, [])
    }

    func testASpotWithNoValueShowsItsIconInTheMenuBar() throws {
        menuBar.insert("pen")
        _ = try script("pen", toml: "title = 'Pen'\nicon = 'pencil.tip'\n[actions.draw]\ntitle = 'Draw on screen'")
        let pen = try sheet("pen")

        XCTAssertTrue(pen.spot.offers(.menuBar))
        let mark = try XCTUnwrap(runs.menuBarMarks.first { $0.id == "pen" }?.mark)
        XCTAssertEqual(mark.symbol, "pencil.tip")
        XCTAssertEqual(mark.content, .icon)
        XCTAssertEqual(mark.summary, "Pen")
    }

    func testAFailedCallAlwaysTellsThePerson() async throws {
        try script(toml: TestSpot.command, "echo gone >&2\nexit 2")
        let sheet = try sheet()
        var failures: [String] = []
        sheet.onReport = { if case .toast(let note) = $0, note.kind == .failure, note.fix == nil { failures.append(note.words) } }

        sheet.pressCard()

        try await wait("the failure") { failures == ["gone"] }
    }

    func testAFailedCallThatPrintsALinkTellsThePersonWithItsFix() async throws {
        try script(toml: TestSpot.command, "printf 'link=x-apple.systempreferences:pane\\n'\necho 'Allow it.' >&2\nexit 1")
        let sheet = try sheet()
        var fixes: [String] = []
        sheet.onReport = { if case .toast(let note) = $0, case .url(let fix) = note.fix { fixes.append("\(note.words) \(fix.absoluteString)") } }

        sheet.pressCard()

        try await wait("the failure") { fixes == ["Allow it. x-apple.systempreferences:pane"] }
    }

    func testAShowFreesItsProcessAndClosesItsPipesOnceItEnds() async throws {
        mkfifo(path("gate"), 0o600)
        try script(toml: "", "read _ < '\(path("gate"))'\nprintf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()
        let before = descriptors()
        runs.panelOpened()
        sheet.open {}
        try await wait("the process") { !sheet.processes.isEmpty }
        weak var process = sheet.processes.first
        weak var script = sheet.processes.first?.script
        let gate = try XCTUnwrap(FileHandle(forWritingAtPath: path("gate")))
        gate.write(Data("\n".utf8))
        try gate.close()

        try await wait("the rows") { sheet.list.shown.count == 1 && sheet.calls.isEmpty }
        try await wait("the freed process") { process == nil && script == nil }
        try await wait("the closed pipes") { self.descriptors() <= before }
    }

    private func descriptors() -> Int {
        Int(proc_pidinfo(getpid(), PROC_PIDLISTFDS, 0, nil, 0)) / MemoryLayout<proc_fdinfo>.size
    }

    func testWhatASheetPrintsDuringItsOpenMotionShowsWhenTheMotionEnds() async throws {
        runs.quit()
        runs = SpotRuns(opening: SheetOpening(motionLength: 30), stopPause: 0.2)
        try script(toml: "", "printf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        runs.opening.moving = "script"
        sheet.open {}
        try await wait("the held frame") { self.runs.opening.waitingFrames == 1 }

        XCTAssertEqual(sheet.list.shown.count, 0)
        runs.opening.moving = nil

        try await wait("the rows") { sheet.list.shown.count == 1 }
    }

    func testASheetOfRowsSaysItsKindWhileItsFirstAnswerWaitsForTheOpenMotion() async throws {
        runs.quit()
        runs = SpotRuns(opening: SheetOpening(motionLength: 30), stopPause: 0.2)
        try script(toml: "", "printf 'frame=\\nclass=gap-inner\\n\\nbox=list\\nrole=list\\n\\ntext=a\\nparent=list\\nvalue=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        runs.opening.moving = "script"
        sheet.open {}
        XCTAssertTrue(sheet.isWaiting)

        try await wait("the kind") { !sheet.isWaiting }
        XCTAssertNil(sheet.panel)
        XCTAssertEqual(sheet.list.shown.count, 0)
        runs.opening.moving = nil
    }

    func testASheetOfPartsWithNoRowsSaysItsKindWhileItsFirstAnswerWaitsForTheOpenMotion() async throws {
        runs.quit()
        runs = SpotRuns(opening: SheetOpening(motionLength: 30), stopPause: 0.2)
        try script(toml: "", "printf 'frame=\\nclass=gap-inner\\n\\ntext=a\\nvalue=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        runs.opening.moving = "script"
        sheet.open {}
        try await wait("the kind of the held answer") { !sheet.isWaiting }

        XCTAssertNil(sheet.panel)
        XCTAssertFalse(sheet.showsField)
        runs.opening.moving = nil
        try await wait("the parts") { sheet.panel != nil }
        XCTAssertFalse(sheet.showsField)
    }

    func testASheetForgetsTheKindOfAHeldAnswerThatItsStoppedReadDrops() async throws {
        runs.quit()
        runs = SpotRuns(opening: SheetOpening(motionLength: 30), stopPause: 0.2)
        try script(toml: "", "printf 'frame=\\nclass=gap-inner\\n\\ntext=a\\nvalue=A\\n'")
        let sheet = try sheet()
        var ended = 0
        runs.onCall = { _ in ended += 1 }
        runs.panelOpened()
        runs.opening.moving = "script"
        sheet.open {}
        try await wait("the kind") { !sheet.isWaiting && !sheet.showsField }

        runs.panelClosed()
        runs.opening.moving = nil
        try await wait("the end of the read") { ended == 1 }

        XCTAssertNil(sheet.panel)
        XCTAssertFalse(sheet.isWaiting)
        XCTAssertTrue(sheet.showsField)
    }

    func testWhatASheetPrintsShowsAfterTheLengthOfItsOpenMotionThoughItsSpringSettlesLater() async throws {
        try script(toml: "", "printf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        runs.opening.moving = "script"

        sheet.open {}

        try await wait("the rows") { sheet.list.shown.count == 1 }
        XCTAssertNil(runs.opening.moving)
    }

    func testTheOpenMotionOfAnotherSheetHoldsNothingOfThisOne() async throws {
        try script(toml: "", "printf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        runs.opening.moving = "other"

        sheet.open {}

        try await wait("the rows") { sheet.list.shown.count == 1 }
    }

    func testAReadStopsWhenThePanelThatWantedItCloses() async throws {
        try script(toml: "places = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=a\\ntitle=A\\n---\\n'\n\(untilRelease)\nprintf 'item=b\\ntitle=B\\n---\\n'\ntouch '\(path("went-on"))'")
        let sheet = try sheet()
        runs.panelOpened()
        try await wait("the first frame") { sheet.list.shown.count == 1 }

        runs.panelClosed()
        XCTAssertEqual(sheet.calls.count, 0)
        try await allEnded()
        openGate()

        XCTAssertFalse(exists("went-on"))
        XCTAssertEqual(sheet.list.shown.map(\.run), ["a"])
    }

    func testClosingASheetLeavesAReadThatThePanelWants() async throws {
        try script(toml: "places = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "sleep 0.2\nprintf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}

        sheet.close()

        try await wait("the row") { sheet.list.shown.count == 1 }
    }

    func testAStreamThatNothingWantsStopsAtItsFirstFrame() async throws {
        try script(toml: "", "printf 'item=a\\ntitle=A\\n---\\n'\n\(untilRelease)\ntouch '\(path("went-on"))'")
        let sheet = try sheet()

        sheet.show()
        try await wait("the row and the end of the call") { sheet.list.shown.count == 1 && sheet.calls.isEmpty }
        try await allEnded()
        openGate()

        XCTAssertFalse(exists("went-on"))
    }

    func testAProcessThatEndedIsLetGoWithNoLaterCall() async throws {
        try script(toml: "", "printf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()

        sheet.show()

        try await wait("the row") { sheet.list.shown.count == 1 && sheet.calls.isEmpty }
        try await wait("no process kept") { self.runs.processes.isEmpty }
    }

    func testAStoppedReadChangesNothing() async throws {
        try script(toml: "", """
        [ -f '\(path("second"))' ] && { sleep 5; exit 0; }
        touch '\(path("second"))'
        printf 'item=a\\ntitle=A\\n'
        """)
        let sheet = try sheet()
        var ended = 0
        runs.onCall = { _ in ended += 1 }
        sheet.open {}
        try await wait("the row") { sheet.list.shown.count == 1 && sheet.calls.isEmpty }
        sheet.show(need: .change)
        XCTAssertFalse(sheet.calls.isEmpty)

        sheet.close()
        try await wait("the end of the stopped read") { ended == 2 }

        XCTAssertEqual(sheet.list.shown.count, 1)
        XCTAssertFalse(sheet.list.hasFailed)
    }

    private static let worker = """
    case "$1" in
      show) printf 'frame=\\ntitle=Sheet\\nclass=gap-inner\\n\\nbutton=go\\ntitle=Go\\nclose=false\\n\\ntext=bar\\nvalue=idle\\n' ;;
      go)
        \(TestSpot.notify) Started
        printf 'frame=\\nclass=gap-inner\\n\\ntext=bar\\nvalue=half\\n---\\n'
        sleep 0.3
        touch '%@'
        \(TestSpot.notify) Done
        printf 'text=bar\\nvalue=done\\n'
        ;;
    esac
    """

    func testAWorkCallGoesOnWithTheSheetAndThePanelClosedAndItsLastPictureStands() async throws {
        takeCalls()
        try script(toml: "", String(format: Self.worker, path("done")))
        let sheet = try sheet()
        var toasts: [String] = []
        sheet.onReport = { if case .toast(let note) = $0 { toasts.append(note.words) } }
        let frames = FrameLog(sheet)
        sheet.open {}
        try await wait("the part") { sheet.panel != nil && sheet.calls.isEmpty }

        sheet.press(try XCTUnwrap(sheet.panel?.parts.first))
        try await wait("the first frame") { sheet.panel?.parts.map(\.title) == ["half"] }
        let call = try XCTUnwrap(sheet.calls.first)
        XCTAssertTrue(call.isAct)
        XCTAssertEqual(call.handler, "go")
        sheet.close()
        runs.panelClosed()
        XCTAssertEqual(sheet.calls.count, 1)

        try await wait("the end of the work") { self.exists("done") && sheet.calls.isEmpty }
        XCTAssertEqual(toasts, ["Started", "Done"])
        XCTAssertEqual(frames.last, "frame=\nclass=gap-inner\n\ntext=bar\nvalue=done\n")
        XCTAssertEqual(sheet.panel?.parts.map(\.title) ?? ["done"], ["done"])
    }

    func testAFrameOfAPickWithNoOpenSheetIsTheWholePicture() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\ndetail=Idle\\n\\nbox=list\\nrole=list\\n\\nitem=a\\nparent=list\\ntitle=A\\n\\ntext=bar\\nvalue=idle\\n' ;;
          press) printf 'frame=\\nclass=gap-inner\\ntitle=Other\\nactive=true\\n\\ntext=bar\\nvalue=work\\n' ;;
        esac
        """)
        let sheet = try sheet()
        runs.panelOpened()
        try await wait("the state") { sheet.state.subtitle == "Idle" }
        sheet.open {}
        sheet.close()

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the new state") { sheet.state.on == true }
        XCTAssertEqual(sheet.state.title, "Other")
        XCTAssertEqual(sheet.list.shown.map(\.run), [])
    }

    func testOpeningASheetWhileACallRunsShowsItsRead() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nbutton=go\\ntitle=Go\\n\\nfield=note\\nvalue=\\n\\ntext=bar\\nvalue=idle\\n' ;;
          go) printf 'frame=\\ntitle=Half\\nprogress=0.5\\n---\\n'; sleep 30 ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the part") { sheet.panel != nil }
        sheet.press(try XCTUnwrap(sheet.panel?.parts.first))
        try await wait("the progress") { sheet.calls.first?.status?.fill == 0.5 }
        sheet.close()
        runs.panelClosed()
        XCTAssertNil(sheet.panel)

        sheet.open {}

        try await wait("the read") { sheet.panel?.parts.last?.title == "idle" }
        XCTAssertEqual(sheet.calls.filter(\.isAct).first?.status?.fill, 0.5)
    }

    func testANewValueEndsTheOlderCallOfThatPartWhoseLateFrameChangesNothing() async throws {
        try script(toml: "", """
        v=$(\(TestSpot.input("value")))
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=false\\n\\nfield=b\\ntype=bool\\nvalue=false\\n\\ntext=out\\nvalue=none\\n' ;;
          a) [ "$v" = true ] && { touch '\(path("a-true"))'; \(untilRelease); touch '\(path("old-a"))'; printf 'frame=\\nclass=gap-inner\\n\\ntext=out\\nvalue=old\\n'; exit 0; }; touch '\(path("new-a"))'; printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=false\\n\\nfield=b\\ntype=bool\\nvalue=true\\n\\ntext=out\\nvalue=new\\n' ;;
          b) \(untilRelease); touch '\(path("b"))'; printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=false\\n\\nfield=b\\ntype=bool\\nvalue=true\\n\\ntext=out\\nvalue=b\\n' ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the parts") { sheet.panel != nil }
        let parts = try XCTUnwrap(sheet.panel?.parts)

        sheet.set(parts[1], to: "true")
        sheet.set(parts[0], to: "true")
        try await wait("the first call of a with true") { self.exists("a-true") }
        sheet.set(parts[0], to: "false")

        try await wait("the new call of a") { sheet.panel?.parts[2].title == "new" }
        openGate()
        try await wait("the end of b") { self.exists("b") && sheet.calls.isEmpty }
        try await allEnded()
        XCTAssertTrue(exists("new-a"))
        XCTAssertTrue(exists("old-a"))
        XCTAssertEqual(sheet.panel?.parts[0].value, "false")
    }

    func testAnOlderCallOfAnotherPartLeavesAPartThatChangedSince() async throws {
        try script(toml: "", """
        v=$(\(TestSpot.input("value")))
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=%s\\n\\nfield=b\\ntype=bool\\nvalue=%s\\n' "$(cat '\(path("a"))' 2>/dev/null || echo false)" "$(cat '\(path("b"))' 2>/dev/null || echo false)" ;;
          a) sleep 0.2; echo "$v" > '\(path("a"))'; printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=true\\n\\nfield=b\\ntype=bool\\nvalue=false\\n' ;;
          b) echo "$v" > '\(path("b"))'; printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=false\\n\\nfield=b\\ntype=bool\\nvalue=true\\n' ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the parts") { sheet.panel != nil }
        let parts = try XCTUnwrap(sheet.panel?.parts)

        sheet.set(parts[0], to: "true")
        sheet.set(parts[1], to: "true")
        try await wait("the read after the older call") { sheet.calls.isEmpty && self.log().count >= 4 }

        XCTAssertEqual(sheet.panel?.parts[1].value, "true")
    }

    func testASecondPressOfARunningPartOrActionRunsItAgain() async throws {
        let shows = [
            "part": "frame=\\nclass=gap-inner\\n\\nbutton=go\\ntitle=Go\\n",
            "action": "button=go\\ntitle=Go\\nscope=spot\\n\\ntext=a\\nvalue=A\\n"
        ]
        for (name, show) in shows {
            try script(name, log: name, """
            case "$1" in
              show) printf '\(show)' ;;
              go) \(untilRelease); echo $$ >> '\(path("went-on-\(name)"))' ;;
            esac
            """)
        }
        let part = try sheet("part")
        let action = try sheet("action")
        let presses: [(name: String, run: SpotRun, shown: () -> Bool, press: () throws -> Void)] = [
            ("part", part, { part.panel != nil }, { part.press(try XCTUnwrap(part.panel?.parts.first)) }),
            ("action", action, { action.spot.frameActions.count == 1 }, { action.run(try XCTUnwrap(action.spot.frameActions.first), item: nil) })
        ]

        for (name, run, shown, press) in presses {
            run.open {}
            try await wait("the \(name)") { shown() }
            try press()
            try await wait("the call of the \(name)") { self.log(name) == ["show", "go"] }
            time += 1
            try press()
            try await wait("the second call of the \(name)") { self.log(name) == ["show", "go", "go"] }
            XCTAssertEqual(run.calls.count, 2, name)
            run.close()
        }
        openGate()
        try await allEnded()

        for name in shows.keys {
            XCTAssertEqual(log("went-on-\(name)").count, 2, name)
        }
    }

    func testAStoppedToggleGoesBack() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", "[ \"$1\" = show ] && { printf 'field=power\ntype=bool\\nclass=card:flex\\nvalue=false\\n'; exit 0; }\nsleep 5")
        let sheet = try sheet()
        runs.panelOpened()
        try await wait("the kind") { sheet.spot.kind == .toggle }

        sheet.pressCard()
        XCTAssertEqual(sheet.state.on, true)
        time += 1
        sheet.pressCard()

        try await wait("the old state") { sheet.state.on == false }
    }

    private static let big = String(repeating: "line \\ one=two\n", count: 2_000_000 / 15)

    func testATwoMegabyteValueOfAPartIsLeftOutOfTheArgumentsAndStdinHoldsIt() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nfield=input\\nvalue=\\n' ;;
          input) printf '%s' "$#" > '\(path("count"))'; cat > '\(path("got"))'; touch '\(path("done"))' ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the part") { sheet.panel != nil }

        sheet.set(try XCTUnwrap(sheet.panel?.parts.first), to: Self.big)

        try await wait("the call") { self.exists("done") }
        XCTAssertEqual(try String(contentsOfFile: path("count"), encoding: .utf8), "1")
        let got = try String(contentsOfFile: path("got"), encoding: .utf8)
        XCTAssertEqual(TextBlock.blocks(in: got).first?.value("input.input"), Self.big)
    }
}
