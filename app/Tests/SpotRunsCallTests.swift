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

    func testAnActThatTakesTooLongWhileThePanelIsOpenMarksItsCardAndTellsNoOne() async throws {
        let failures = try await failuresOfAnActThatTakesTooLong(isPanelOpen: true)

        XCTAssertEqual(failures, [])
    }

    func testAnActThatTakesTooLongWhileThePanelIsClosedTellsItInAToast() async throws {
        let failures = try await failuresOfAnActThatTakesTooLong(isPanelOpen: false)

        XCTAssertEqual(failures, ["Script took too long, so Openspot stopped it."])
    }

    private func failuresOfAnActThatTakesTooLong(isPanelOpen: Bool) async throws -> [String] {
        runs = SpotRuns(runLimit: 0.3)
        runs.isPanelOpen = isPanelOpen
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) sleep 30 ;;
        esac
        """)
        let sheet = try sheet()
        var failures: [String] = []
        sheet.onReport = { if case .toast(let note) = $0, note.kind == .failure { failures.append(note.words) } }
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the time limit") { sheet.failure != nil }
        XCTAssertEqual(sheet.failure, "Script took too long, so Openspot stopped it.")
        return failures
    }

    func testAnActPastItsLimitEndsThoughItPrintedABlock() async throws {
        runs = SpotRuns(runLimit: 0.5)
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) echo $$ > '\(path("pid"))'; printf 'out=\\n\\n'; sleep 30 ;;
        esac
        """)
        let sheet = try sheet()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the start of the act") { !self.log("pid").isEmpty }
        let pid = try XCTUnwrap(Int32(log("pid")[0]))
        try await wait("the end of the act") { kill(pid, 0) != 0 }
    }

    func testAnActThatLeavesWorkBehindAnswersAtOnceAndItsWorkOutlivesTheLimitAsItsSpot() async throws {
        let clock = FakeClock()
        runs = SpotRuns(runLimit: 0.5, clock: clock.value)
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) sh -c 'echo $$ > "\(path("job.new"))"; mv "\(path("job.new"))" "\(path("job"))"; exec sleep 30' & ;;
        esac
        """)
        let sheet = try sheet()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the job") { !self.log("job").isEmpty }
        let job = try XCTUnwrap(Int32(log("job")[0]))
        defer { kill(job, SIGKILL) }
        try await wait("the answer of the act") { sheet.calls.isEmpty }
        clock.advance(by: 1)
        XCTAssertEqual(kill(job, 0), 0)
        XCTAssertEqual(runs.callers.caller(of: job)?.spot.id, sheet.spot.id)
    }

    func testASpotHoldsOneJobAtATimeIsOnWhileItLivesAndAStopEndsIt() async throws {
        let sheet = try jobSheet()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the first job") { self.log("jobs").count == 1 && sheet.isOn }
        let first = try XCTUnwrap(Int32(log("jobs")[0]))
        defer { kill(first, SIGKILL) }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the second job") { self.log("jobs").count == 2 }
        let second = try XCTUnwrap(Int32(log("jobs")[1]))
        defer { kill(second, SIGKILL) }
        try await wait("the end of the first job") { kill(first, 0) != 0 }
        XCTAssertEqual(kill(second, 0), 0)
        XCTAssertTrue(sheet.isOn)

        runs.stopJob(of: sheet.spot.id)

        try await wait("the end of the second job and of the card's light") { kill(second, 0) != 0 && !sheet.isOn && !self.runs.hasJob(sheet.spot.id) }
    }

    func testTheJobOfASpotEndsWhenTheSpotIsRemoved() async throws {
        let sheet = try jobSheet()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the job") { self.log("jobs").count == 1 && self.runs.hasJob(sheet.spot.id) }
        let job = try XCTUnwrap(Int32(log("jobs")[0]))
        defer { kill(job, SIGKILL) }

        try FileManager.default.removeItem(at: folder.appendingPathComponent("script.spot"))
        _ = try scanned()

        try await wait("the end of the job") { kill(job, 0) != 0 }
    }

    func testALateFrameOfAJobChangesItsCard() async throws {
        let sheet = try await lateSheet()
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the job") { self.runs.hasJob(sheet.spot.id) }

        FileManager.default.createFile(atPath: path("gate"), contents: nil)

        try await wait("the late rows") { sheet.list.shown.map(\.title) == ["B1"] }
    }

    func testALateFrameOfAHeadAloneChangesTheTitleAndDetailOfItsCard() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show) printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) ( until [ -f '\(path("gate"))' ]; do sleep 0.05; done; printf 'frame=\\ntitle=2\\ndetail=Later\\n---\\n' ) & ;;
        esac
        """)
        let sheet = try sheet()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the job") { self.runs.hasJob(sheet.spot.id) }

        FileManager.default.createFile(atPath: path("gate"), contents: nil)

        try await wait("the late head") { sheet.shownState.title == "2" && sheet.shownState.subtitle == "Later" }
        XCTAssertEqual(sheet.list.shown.map(\.title), ["A"])
    }

    func testTheHeadOfAPressChangesTheTitleAndDetailOfItsCardAtOnce() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show) [ ! -f '\(path("gate"))' ] || exec sleep 30; printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) touch '\(path("gate"))'; printf 'frame=\\ntitle=2\\ndetail=Pressed\\n' ;;
        esac
        """)
        let sheet = try sheet()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the head of the press") { sheet.shownState.title == "2" && sheet.shownState.subtitle == "Pressed" }
    }

    func testOnlyTheNewestJobOfASpotChangesItsCard() async throws {
        let sheet = try await lateSheet()
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the first job") { self.log().filter { $0 == "press" }.count == 1 && self.runs.hasJob(sheet.spot.id) }
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the second job") { self.log().filter { $0 == "press" }.count == 2 && self.runs.hasJob(sheet.spot.id) }

        FileManager.default.createFile(atPath: path("gate"), contents: nil)

        try await wait("the rows of the second job") { sheet.list.shown.map(\.title) == ["B2"] }
    }

    func testAnOlderJobThatPrintsAfterTheNewestOneEndedLeavesItsCard() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press)
            if [ "$(grep -c '^press' '\(path("log"))')" = 1 ]; then
              ( trap '' TERM; until [ -f '\(path("gate"))' ]; do sleep 0.05; done; printf 'frame=\\ntitle=2\\n\\nitem=b\\ntitle=B1\\n---\\n'; echo done >> '\(path("log"))' ) &
            else
              ( sleep 0.3; printf 'frame=\\ntitle=2\\n\\nitem=b\\ntitle=B2\\n---\\n' ) &
            fi ;;
        esac
        """)
        runs = SpotRuns(environment: environment, stopPause: 60)
        let sheet = try sheet()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the first job") { self.runs.hasJob(sheet.spot.id) }
        let first = try XCTUnwrap(runs.jobs[sheet.spot.id]?.process)
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the end of the second job") { sheet.list.shown.map(\.title) == ["B2"] && !self.runs.hasJob(sheet.spot.id) }
        let end = expectation(description: "the end of the first job")
        first.onGroupEnd { end.fulfill() }

        FileManager.default.createFile(atPath: path("gate"), contents: nil)

        await fulfillment(of: [end], timeout: 30)
        XCTAssertEqual(log().last, "done")
        XCTAssertEqual(sheet.list.shown.map(\.title), ["B2"])
    }

    func testWhatAJobWritesToStderrAfterItsAnswerGoesToTheTimelineOfItsSpot() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) ( until [ -f '\(path("gate"))' ]; do sleep 0.05; done; echo 'half way' >&2 ) & ;;
        esac
        """)
        let sheet = try sheet()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }
        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))
        try await wait("the job") { self.runs.hasJob(sheet.spot.id) }

        FileManager.default.createFile(atPath: path("gate"), contents: nil)

        try await wait("the entry") { self.runs.timeline.list(Timeline.Query(spots: [sheet.spot.id]), at: self.clock.time)?.contains { $0.value == "half way" } == true }
    }

    private func lateSheet() async throws -> SpotRun {
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) n=$(grep -c '^press' '\(path("log"))'); ( until [ -f '\(path("gate"))' ]; do sleep 0.05; done; printf 'frame=\\ntitle=2\\n\\nitem=b\\ntitle=B%s\\n---\\n' "$n" ) & ;;
        esac
        """)
        let sheet = try sheet()
        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }
        return sheet
    }

    private func jobSheet() throws -> SpotRun {
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\ntitle=1\\n\\nitem=a\\ntitle=A\\n' ;;
          press) sh -c 'echo $$ >> "\(path("jobs"))"; exec sleep 30' & ;;
        esac
        """)
        return try sheet()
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

    func testAPrintedErrorTellsThePersonWithTheLinkOfItsBlockAtAnyExitCode() async throws {
        let answer = "error=Allow it.\\nlink=https://a.b/fix\\n"
        for body in ["printf '\(answer)'", "printf '\(answer)'\nexit 1", "printf '\(answer)'\necho noise >&2\nexit 1", "printf '\(answer)---\\n'\necho noise >&2\nexit 1", "printf 'error=Allow it.\\n\\nlink=https://a.b/fix\\n'"] {
            try script(toml: TestSpot.command, body)
            let sheet = try sheet()
            var fixes: [String] = []
            sheet.onReport = { if case .toast(let note) = $0, note.kind == .failure { fixes.append(note.fix.map { "\(note.words) \($0)" } ?? note.words) } }

            sheet.pressCard()

            try await wait("the failure of \(body)") { !fixes.isEmpty }
            XCTAssertEqual(fixes, ["Allow it. \(Fix.url(URL(string: "https://a.b/fix")!))"], body)
        }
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
        try script(toml: "places = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=a\\ntitle=A\\n---\\n'\nsleep 5\ntouch '\(path("went-on"))'")
        let sheet = try sheet()
        runs.panelOpened()
        try await wait("the first frame") { sheet.list.shown.count == 1 }

        runs.panelClosed()
        try await allEnded()

        XCTAssertFalse(exists("went-on"))
        XCTAssertEqual(sheet.calls.count, 0)
    }

    func testClosingASheetLeavesAReadThatThePanelWants() async throws {
        try script(toml: "places = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "sleep 0.2\nprintf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}

        sheet.close()

        try await wait("the row") { sheet.list.shown.count == 1 }
    }

    func testAStreamThatNothingWantsStopsAfterItsFirstFrame() async throws {
        try script(toml: "", "printf 'item=a\\ntitle=A\\n---\\n'\nsleep 5\ntouch '\(path("went-on"))'")
        let sheet = try sheet()

        sheet.show()
        try await wait("the row") { sheet.list.shown.count == 1 }
        try await allEnded()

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
        XCTAssertEqual(call.kind, .work)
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
        XCTAssertEqual(sheet.calls.filter { $0.kind == .work }.first?.status?.fill, 0.5)
    }

    func testANewValueStopsTheOlderCallOfThatPartAndNoOther() async throws {
        try script(toml: "", """
        v=$(\(TestSpot.input("value")))
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=false\\n\\nfield=b\\ntype=bool\\nvalue=false\\n\\ntext=out\\nvalue=none\\n' ;;
          a) [ "$v" = true ] && { touch '\(path("a-true"))'; sleep 30; touch '\(path("old-a"))'; exit 0; }; touch '\(path("new-a"))'; printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=false\\n\\nfield=b\\ntype=bool\\nvalue=true\\n\\ntext=out\\nvalue=new\\n' ;;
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
        XCTAssertFalse(exists("old-a"))
        XCTAssertEqual(sheet.panel?.parts[0].value, "false")
    }

    func testASecondPressOfARunningPartOrActionStopsItAndChangesNothing() async throws {
        let shows = [
            "part": "frame=\\nclass=gap-inner\\n\\nbutton=go\\ntitle=Go\\n",
            "action": "button=go\\ntitle=Go\\nscope=spot\\n\\ntext=a\\nvalue=A\\n"
        ]
        for (name, show) in shows {
            try script(name, log: name, """
            case "$1" in
              show) printf '\(show)' ;;
              go) sleep 5; touch '\(path("went-on-\(name)"))' ;;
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
            XCTAssertTrue(run.calls.isEmpty, name)
            run.close()
        }
        try await allEnded()

        for name in shows.keys {
            XCTAssertFalse(exists("went-on-\(name)"), name)
            XCTAssertEqual(log(name), ["show", "go"], name)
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
