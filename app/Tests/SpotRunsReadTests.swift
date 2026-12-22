import XCTest
@testable import OpenspotCore

@MainActor
final class SpotRunsReadTests: SpotRunsCase {
    func testAnOpenAtLaunchWaitsForEachReadAndServesTheNextOpen() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", "echo run >> '\(path("runs"))'\nsleep 0.1\nprintf 'frame=\\ntitle=Read\\n'")
        let sheet = try sheet()

        runs.panelOpened()
        XCTAssertTrue(runs.isShowing)
        try await wait("the answer") { !self.runs.isShowing }
        runs.panelClosed()
        runs.panelOpened()

        XCTAssertFalse(runs.isShowing)
        XCTAssertEqual(sheet.state.title, "Read")
        XCTAssertEqual(try String(contentsOfFile: path("runs"), encoding: .utf8), "run\n")
    }

    private func long(_ first: String = "a") -> String {
        "/usr/bin/awk 'BEGIN { print \"item=\(first)\\ntitle=First\\n\"; for (i = 0; i < 9000; i++) print \"item=row-\" i \"\\ntitle=A row with a long title \" i \"\\n\" }'"
    }

    func testALongListThatPrintsTheSameAgainIsReadOnceAndKeptOnce() async throws {
        try script(toml: "places = ['card', 'search']", long())
        let sheet = try sheet()
        try await wait("the first answer") { sheet.list.shown.count == 9001 && !self.runs.isShowing }
        let reads = log().count
        let first = try XCTUnwrap(sheet.shownAnswer?.frame.items.withUnsafeBufferPointer(\.baseAddress))

        _ = try self.sheet()
        sheet.show(need: .change)
        try await wait("the second answer") { self.log().count == reads + 1 && !self.runs.isShowing }

        XCTAssertEqual(sheet.shownAnswer?.frame.items.withUnsafeBufferPointer(\.baseAddress), first)
        XCTAssertEqual(sheet.list.all.withUnsafeBufferPointer(\.baseAddress), first)
        XCTAssertEqual(sheet.list.shown.withUnsafeBufferPointer(\.baseAddress), first)
    }

    func testALongListThatPrintsAnotherRowOfTheSameLengthIsReadAgain() async throws {
        try script(toml: "places = ['card', 'search']", long())
        let sheet = try sheet()
        sheet.show(need: .change)
        try await wait("the first answer") { sheet.list.shown.first?.run == "a" && !self.runs.isShowing }

        try script(toml: "places = ['card', 'search']", long("b"))
        _ = try self.sheet()
        sheet.show(need: .change)

        try await wait("the new row") { sheet.list.shown.first?.run == "b" }
    }

    func testRowsOfTheSearchThatChangeWhileThePanelIsHiddenAreReadOnceWhenItOpens() async throws {
        try script(toml: "places = ['card', 'search']", "echo run >> '\(path("runs"))'\nprintf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()
        let reads = { (try? String(contentsOfFile: self.path("runs"), encoding: .utf8)) ?? "" }
        try await wait("the read ahead") { sheet.list.shown.count == 1 && !self.runs.isShowing }

        runs.showSearchRows()
        runs.showSearchRows()
        XCTAssertFalse(runs.isShowing)
        XCTAssertEqual(reads(), "run\n")

        runs.panelOpened()
        try await wait("the read of the open") { reads() == "run\nrun\n" && !self.runs.isShowing }
        XCTAssertTrue(runs.staleSearchRows.isEmpty)
    }

    func testARowsReadThatACloseCutsIsReadAgainWhenThePanelOpens() async throws {
        try script(toml: "places = ['card', 'search']", "echo run >> '\(path("runs"))'\n[ -f '\(path("slow"))' ] && exec /bin/sleep 60\nprintf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()
        let reads = { (try? String(contentsOfFile: self.path("runs"), encoding: .utf8)) ?? "" }
        try await wait("the read ahead") { sheet.list.shown.count == 1 && !self.runs.isShowing }
        runs.panelOpened()
        FileManager.default.createFile(atPath: path("slow"), contents: nil)
        runs.panelClosed()
        runs.showSearchRows()
        sheet.open {}
        try await wait("the read of the sheet") { reads() == "run\nrun\n" }

        sheet.close()
        try await wait("the cut") { !self.runs.isShowing }
        try FileManager.default.removeItem(atPath: path("slow"))
        runs.panelOpened()

        try await wait("the read again") { reads() == "run\nrun\nrun\n" && !self.runs.isShowing }
    }

    func testAnOpenAfterAQuitStartsNoRead() throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\ntitle=Read\\n'")
        _ = try sheet()

        runs.quit()
        runs.panelOpened()

        XCTAssertFalse(runs.isShowing)
    }

    func testAReadThatAnswersWithItsHeadAtItsEndIsReadingUntilTheAnswerIsIn() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\ntitle=Read\\n'")
        let sheet = try sheet()

        runs.panelOpened()
        try await wait("the end of the read") { !self.runs.isShowing }

        XCTAssertEqual(sheet.state.title, "Read")
    }

    func testEachCallKnowsTheIDOfItsSpot() async throws {
        try script("coffee", toml: "", "printf 'item=%s\\n' \"$OPENSPOT_ID\"")
        let command = try XCTUnwrap(try scanned().spots.first { $0.id == "coffee" })

        let items = try await command.items(timeout: 60).items

        XCTAssertEqual(items.map(\.run), ["coffee"])
    }

    func testALaterFrameOfAReadWithABlockReplacesItsValue() async throws {
        try script(toml: "", "printf 'frame=\\nmain=m\\n\\ntext=m\\nvalue=3\\n---\\n'\nsleep 0.05\nprintf 'frame=\\n\\ntext=b\\nvalue=B\\n---\\n'")
        let sheet = try sheet()
        let frames = FrameLog(sheet)

        runs.panelOpened()
        sheet.open {}

        try await wait("the later frame") { frames.last?.contains("B") == true }
        XCTAssertEqual(sheet.reading.value?.title, "B")
    }

    func testALaterFrameWithARootReplacesThePartsOfTheRead() async throws {
        try script(toml: "", "printf 'frame=\\nclass=gap-inner\\ntitle=S\\n\\ntext=a\\nvalue=A\\n\\ntext=b\\nvalue=B\\n---\\n'\nsleep 0.05\nprintf 'frame=\\nclass=gap-inner\\ntitle=S\\n\\ntext=a\\nvalue=A2\\n---\\n'")
        let sheet = try sheet()
        let frames = FrameLog(sheet)

        runs.panelOpened()
        sheet.open {}

        try await wait("the later frame") { frames.frames.count == 2 }
        XCTAssertEqual(sheet.panel?.parts.map(\.id), ["a"])
        XCTAssertEqual(sheet.panel?.parts.first?.title, "A2")
    }

    func testALaterFrameOfOnlyAHeadKeepsTheList() async throws {
        try script(toml: "", "printf 'frame=\\ntitle=L\\n\\nitem=a\\ntitle=A\\n---\\n'\nsleep 0.05\nprintf 'frame=\\ntitle=L\\n---\\n'")
        let sheet = try sheet()
        let frames = FrameLog(sheet)

        runs.panelOpened()
        sheet.open {}

        try await wait("the later frame") { frames.frames.count == 2 }
        XCTAssertEqual(sheet.list.shown.map(\.run), ["a"])
    }

    func testALaterFrameWithNoRootChangesOnlyThePartsItPrints() async throws {
        try script(toml: "", "printf 'frame=\\nclass=gap-inner\\ntitle=S\\n\\ntext=a\\nvalue=A\\n\\ntext=b\\nvalue=B\\n---\\n'\nsleep 0.05\nprintf 'text=a\\nvalue=A2\\n---\\n'")
        let sheet = try sheet()
        let frames = FrameLog(sheet)

        runs.panelOpened()
        sheet.open {}

        try await wait("the later frame") { frames.frames.count == 2 }
        XCTAssertEqual(sheet.panel?.parts.map(\.id), ["a", "b"])
        XCTAssertEqual(sheet.panel?.parts.first?.title, "A2")
    }

    func testABigFrameAndASmallFrameAfterItShowInTheirOrder() async throws {
        try script(toml: "", """
        i=0
        while [ $i -lt 3000 ]; do printf 'item=r%s\\ntitle=Row number %s\\n\\n' $i $i; i=$((i+1)); done
        printf -- '---\\nframe=\\n\\nitem=last\\ntitle=Last\\n---\\n'
        """)
        let sheet = try sheet()
        let frames = FrameLog(sheet)

        runs.panelOpened()
        sheet.open {}

        try await wait("both frames", seconds: 60) { frames.frames.count == 2 }
        XCTAssertGreaterThan(frames.frames.first?.utf8.count ?? 0, 64 << 10)
        XCTAssertEqual(sheet.list.shown.map(\.run), ["last"])
    }

    func testEachReadKnowsWhyItRuns() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true\n\"openspot.sheet.open\" = true", "\(TestSpot.event)\necho \"$ev\" >> '\(path("reasons"))'\n\(TestSpot.frame)")
        let sheet = try sheet()
        var expected: [String] = []
        func step(_ reason: String, _ act: () -> Void) async throws {
            time += 10
            act()
            expected.append(reason)
            try await wait("the \(reason) read") { self.log("reasons") == expected }
            try await wait("the end of the \(reason) read") { !self.runs.isShowing }
        }

        try await step("openspot.panel.open") { runs.panelOpened() }
        try await step("openspot.sheet.open") { sheet.open(onReady: {}) }
        try await step("openspot.spot.change") { sheet.show(need: .change) }
    }

    func testAReadOnItsClockSaysSo() async throws {
        try script(toml: "[on]\nevery = 60", "\(TestSpot.event)\necho \"$ev\" >> '\(path("reasons"))'\nprintf 'frame=\\ntitle=1\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open(onReady: {})
        try await wait("the sheet read") { self.log("reasons") == ["openspot.sheet.open"] && !self.runs.isShowing }

        time += 61
        runs.raise(.clock)

        try await wait("the timer read") { self.log("reasons") == ["openspot.sheet.open", "every"] }
    }

    func testAReadOfTheSearchSaysSo() async throws {
        try script(toml: "\(TestSpot.sheet)\n\"openspot.sheet.text\" = true", "\(TestSpot.event)\necho \"$ev $*\" >> '\(path("reasons"))'\n\(TestSpot.frame)")
        let sheet = try sheet()

        sheet.open(onReady: {})
        try await wait("the first read") { self.log("reasons") == ["openspot.sheet.open show"] }
        sheet.search("k")

        try await wait("the search read") { self.log("reasons") == ["openspot.sheet.open show", "openspot.sheet.text openspot.sheet.text"] }
    }

    func testAReadOfTheSearchSendsTheFieldsOfTheSheetWithTheText() async throws {
        try script(toml: "\(TestSpot.sheet)\n\"openspot.sheet.text\" = true", "\(TestSpot.event)\n[ \"$ev\" = openspot.sheet.text ] && printf '%s\\n' \"$in\" >> '\(path("stdin"))'\nprintf 'frame=\\nclass=gap-inner\\n\\nfield=note\\nvalue=hello\\n'")
        let sheet = try sheet()
        sheet.open(onReady: {})
        try await wait("the sheet") { sheet.panel?.inputs == [.init(key: "note", value: "hello")] }

        sheet.search("k")

        try await wait("the search read") { self.log("stdin").contains("input.openspot.value=k") }
        XCTAssertEqual(log("stdin").filter { !$0.hasPrefix("input.openspot.alt=") }, ["input.note=hello", "input.openspot.value=k"])
    }

    func testAnOpenAtLaunchRunsNoScriptThatReadsOnlyAtItsSheet() async throws {
        try script(toml: "", "echo run >> '\(path("runs"))'")
        _ = try sheet()

        runs.panelOpened()

        XCTAssertFalse(runs.isShowing)
        XCTAssertFalse(exists("runs"))
    }

    func testEachScriptHasOneSheet() throws {
        try script("cups", toml: "places = []\n[on]\nevery = 30")
        try script("tool", toml: "")
        try script("once")

        let scan = try scanned()

        XCTAssertEqual(Set(runs.byID.keys), ["cups", "tool", "once"])
        XCTAssertEqual(Set(scan.spots.map(\.id)), ["cups", "tool", "once"])
        XCTAssertEqual(scan.spots.first { $0.id == "cups" }?.headerState.isOnPanel, false)
    }

    func testASheetReportsItsFrameAndKeepsItsRowsPartsAndValue() async throws {
        try script(toml: "", "printf 'frame=\\nclass=gap-inner\\n\\ntext=m\\nvalue=3\\ncolor=good\\nclass=menubar:flex\\n\\nbox=list\\nrole=list\\n\\nitem=a\\nparent=list\\ntitle=A\\n\\ntext=b\\nvalue=B\\n'")
        let sheet = try sheet()
        let frames = FrameLog(sheet)

        sheet.open {}

        try await wait("the answer") { sheet.list.shown.count == 1 }
        XCTAssertEqual(frames.last, "frame=\nclass=gap-inner\n\ntext=m\nvalue=3\ncolor=good\nclass=menubar:flex\n\nbox=list\nrole=list\n\nitem=a\nparent=list\ntitle=A\n\ntext=b\nvalue=B\n")
        XCTAssertEqual(sheet.panel?.parts.map(\.id), ["m", "b"])
        XCTAssertEqual(sheet.reading.value?.title, "3")
        XCTAssertEqual(sheet.reading.value?.tone, .good)
        XCTAssertTrue(sheet.isOpen)
    }

    func testAScriptThatLeavesTheFolderLosesItsSheetAndItsRead() async throws {
        let url = try script(toml: "", "sleep 3\ntouch '\(path("went-on"))'")
        let sheet = try sheet()
        sheet.show()
        try await wait("the start of the script") { self.exists("pids") }

        try FileManager.default.removeItem(at: url)
        _ = try scanned()
        try await allEnded()

        XCTAssertNil(runs.byID["script"])
        XCTAssertFalse(exists("went-on"))
    }

    func testARequestJoinsTheReadThatRuns() async throws {
        try script(toml: "", "sleep 0.2\nprintf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()

        sheet.show()
        sheet.show()
        sheet.show()

        try await wait("the row") { sheet.list.shown.count == 1 }
        XCTAssertEqual(log(), ["show"])
    }

    func testAPanelOpenAndASheetOpenAtOnceOrWithinFiveSecondsRunOnce() async throws {
        try script(toml: "places = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "sleep 0.2\nprintf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()

        runs.panelOpened()
        sheet.open {}
        try await wait("the row") { sheet.list.shown.count == 1 && !self.runs.isShowing }
        XCTAssertEqual(log(), ["show"])
        sheet.close()
        sheet.open {}
        time += 4
        sheet.close()
        sheet.open {}

        XCTAssertTrue(sheet.calls.isEmpty)
        XCTAssertEqual(log(), ["show"])
    }

    func testASheetOpenThatTheSpotListsReadsAfterAYoungPanelAnswer() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true\n\"openspot.sheet.open\" = true", "\(TestSpot.event)\necho \"$ev\" >> '\(path("reasons"))'\nprintf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()

        runs.panelOpened()
        try await wait("the row") { sheet.list.shown.count == 1 }
        sheet.open {}

        try await wait("the sheet read") { self.log("reasons") == ["openspot.panel.open", "openspot.sheet.open"] }
    }

    func testASheetOpenBetweenTheFrameOfAPanelReadAndItsEndReadsAsTheSheetOpen() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true\n\"openspot.sheet.open\" = true", "\(TestSpot.event)\necho \"$ev\" >> '\(path("reasons"))'\nprintf 'item=a\\ntitle=A\\n---\\n'\n\(untilRelease)")
        let sheet = try sheet()

        runs.panelOpened()
        try await wait("the row") { sheet.list.shown.count == 1 }
        sheet.open {}
        openGate()

        try await wait("the sheet read", seconds: 20) { self.log("reasons") == ["openspot.panel.open", "openspot.sheet.open"] }
    }

    func testASheetOpenThatTheSpotListsDuringAPanelReadReadsAgain() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true\n\"openspot.sheet.open\" = true", "sleep 0.2\n\(TestSpot.event)\necho \"$ev\" >> '\(path("reasons"))'\n\(TestSpot.frame)")
        let sheet = try sheet()

        runs.panelOpened()
        sheet.open {}

        try await wait("the second read") { self.log("reasons").count == 2 }
        XCTAssertEqual(log("reasons").first, "openspot.panel.open")
    }

    func testAnAnswerOlderThanFiveSecondsIsReadAgain() async throws {
        try script(toml: "", "printf 'item=a\\ntitle=A\\n'")
        let sheet = try sheet()
        sheet.open {}
        try await wait("the row") { sheet.list.shown.count == 1 && !self.runs.isShowing }
        sheet.close()

        time += 5
        sheet.open {}

        try await wait("the second read") { self.log().count == 2 }
    }

    func testASheetWithNothingToTypeOpensAfterAPanelCloseWithItsPartsAtOnce() async throws {
        try script(toml: "", "printf 'frame=\\nclass=gap-inner\\n\\ntext=bar\\nvalue=Go\\n\\nbox=list\\nrole=list\\n\\nitem=a\\nparent=list\\ntitle=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}
        try await wait("the parts") { sheet.panel != nil && !sheet.isShowing }
        runs.panelClosed()
        runs.panelOpened()
        var partsAtOpen: String?

        sheet.open(waits: true) { partsAtOpen = sheet.panel?.parts.first?.title }

        XCTAssertEqual(partsAtOpen, "Go")
        XCTAssertEqual(sheet.list.shown.map(\.run), ["a"])
        XCTAssertEqual(log(), ["show"])
    }

    func testASheetWithNothingToTypeReadsAgainAfterFiveSecondsAndKeepsItsPartsMeanwhile() async throws {
        try script(toml: "", "sleep 0.2\nprintf 'frame=\\nclass=gap-inner\\n\\ntext=bar\\nvalue=Go\\n\\nbox=list\\nrole=list\\n\\ntext=a\\nparent=list\\nvalue=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}
        try await wait("the parts") { sheet.panel != nil && !sheet.isShowing }
        runs.panelClosed()
        runs.panelOpened()
        time += 5

        sheet.open {}

        XCTAssertEqual(sheet.panel?.parts.first?.title, "Go")
        XCTAssertTrue(sheet.isShowing)
        try await wait("the second read") { self.log().count == 2 && !sheet.isShowing }
        XCTAssertEqual(sheet.panel?.parts.first?.title, "Go")
    }

    func testASheetWithAFieldDropsWhatWasTypedWhenItClosesAndReadsAgain() async throws {
        try script(toml: "", "printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\nvalue=\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}
        try await wait("the field") { sheet.panel != nil && !sheet.isShowing }
        sheet.set(try XCTUnwrap(sheet.panel?.parts.first), to: "typed")
        sheet.close()
        runs.panelClosed()
        runs.panelOpened()

        XCTAssertNil(sheet.panel)
        sheet.open {}

        try await wait("the second read") { self.log().filter { $0 == "show" }.count == 2 && sheet.panel != nil }
        XCTAssertEqual(sheet.panel?.parts.first?.value, "")
    }

    func testAViewSendsAValueToItsSpotWithItsID() async throws {
        try script(toml: "views = ['steps.swift']", "[ \"$1\" = steps ] && \(TestSpot.input("value")) > '\(path("value"))'\nprintf 'frame=\\nclass=gap-inner\\n\\nsteps=steps\\n'")
        let sheet = try sheet()
        sheet.open {}
        try await wait("the view") { sheet.panel != nil && !sheet.isShowing }

        sheet.set(try XCTUnwrap(sheet.panel?.parts.first { $0.kind == "steps" }), to: "pick 4 ecology")

        try await wait("the call") { self.log("value") == ["pick 4 ecology"] }
    }

    func testATimerReadAlwaysRuns() async throws {
        menuBar.insert("fast")
        try script("fast", toml: "[on]\nevery = 1", "printf 'frame=\\ntitle=1\\n'")
        _ = try scanned()
        try await wait("the first read") { self.log().count == 1 && !self.runs.isShowing }

        time += 1
        runs.raise(.clock)

        try await wait("the second read") { self.log().count == 2 }
    }

    func testAWakeReadsAWantedScriptWithANumberAtOnceAsATimerRead() async throws {
        menuBar.insert("script")
        try script(toml: "[on]\nevery = 600", "\(TestSpot.event)\necho \"$ev\" >> '\(path("reasons"))'\n\(TestSpot.frame)")
        try script("idle", toml: "[on]\nevery = 600", log: "idle", "printf 'text=b\\nvalue=B\\n'")
        _ = try scanned()
        try await wait("the first read") { self.log("reasons") == ["every"] && !self.runs.isShowing }

        time += 10
        runs.woke()

        XCTAssertEqual(runs.byID["idle"]?.calls.isEmpty, true)
        try await wait("the wake read") { self.log("reasons") == ["every", "every"] }
        XCTAssertEqual(log("idle"), [])
    }

    func testANumberInReadReadsAnOpenSheetOnItsTimerWithAYoungAnswer() async throws {
        try script(toml: "[on]\nevery = 1", "printf 'frame=\\nclass=gap-inner\\n\\ntext=a\\nvalue=A\\n'")
        let sheet = try sheet()
        XCTAssertTrue(sheet.calls.isEmpty)
        XCTAssertEqual(log(), [])

        runs.panelOpened()
        sheet.open {}
        try await wait("the first read") { sheet.panel != nil && sheet.calls.isEmpty }
        XCTAssertEqual(log(), ["show"])

        time += 1
        try await wait("the read from the timer") { self.log() == ["show", "every"] }

        try await wait("the end of the timer read") { sheet.calls.isEmpty }
        sheet.close()
        XCTAssertFalse(runs.clockWatch.isWaiting)
        time += 1
        XCTAssertTrue(sheet.calls.isEmpty)
        XCTAssertEqual(log(), ["show", "every"])
    }

    func testAScriptThatPrintsEveryIsNotReadAgain() async throws {
        try script(toml: "", "printf 'on=clock.1\\n\\nframe=\\nclass=gap-inner\\n\\ntext=a\\nvalue=A\\n'")
        let sheet = try sheet()

        sheet.open {}
        try await wait("the part") { sheet.panel != nil && sheet.calls.isEmpty }

        XCTAssertFalse(runs.clockWatch.isWaiting)
        XCTAssertEqual(log(), ["show"])
        sheet.close()
    }

    func testEachScriptIsReadWhenItsTimePasses() async throws {
        menuBar.insert("fast")
        try script("fast", toml: "[on]\nevery = 5", log: "fast", "printf 'frame=\\ntitle=1\\n'")
        menuBar.insert("slow")
        try script("slow", toml: "[on]\nevery = 60", log: "slow", "printf 'frame=\\ntitle=1\\n'")
        _ = try scanned()
        try await wait("the first reads") { self.log("fast").count == 1 && self.log("slow").count == 1 && !self.runs.isShowing }

        time += 4
        runs.raise(.clock)
        XCTAssertEqual(runs.byID["fast"]?.calls.isEmpty, true)
        XCTAssertEqual(log("fast").count, 1)

        time += 1
        runs.raise(.clock)
        try await wait("the next read") { self.log("fast").count == 2 }
        XCTAssertEqual(log("slow").count, 1)
    }

    func testATimerReadIsWantedByTheMenuBarAlwaysAndByACardOnThePanelWithThePanelOpen() async throws {
        menuBar.insert("tray")
        try script("tray", toml: "[on]\nevery = 5", log: "tray", "printf 'frame=\\ntitle=1\\n'")
        try script("placed", toml: "[on]\nevery = 5", log: "placed", "printf 'frame=\\ntitle=1\\n'")
        try script("idle", toml: "[on]\nevery = 5", log: "idle", "printf 'frame=\\ntitle=1\\n'")

        _ = try scanned()
        runs.take(panel: ["placed"])
        try await wait("the tray read") { self.log("tray").count == 1 }
        XCTAssertEqual(log("placed"), [])

        runs.panelOpened()
        try await wait("the placed read") { self.log("placed").count == 1 }
        XCTAssertEqual(log("idle"), [])
    }

    func testAnOpenPanelReadsEachCardOnThePanelOnceAtItsEventOrWithSpotWant() async throws {
        try script("sheeted", toml: "", log: "sheeted", "\(TestSpot.event)\necho \"$ev\" >> '\(path("reasons"))'\nprintf 'frame=\\ntitle=1\\n'")
        try script("paneled", toml: "[on]\n\"openspot.panel.open\" = true", log: "paneled", "\(TestSpot.event)\necho \"$ev\" >> '\(path("reasons"))'\nprintf 'frame=\\ntitle=1\\n'")
        try script("evented", toml: "[on]\n\"openspot.device.connect\" = true", log: "evented", "\(TestSpot.event)\necho \"$ev\" >> '\(path("reasons"))'\nprintf 'frame=\\ntitle=1\\n'")
        _ = try scanned()
        runs.take(panel: ["sheeted", "paneled", "evented"])

        runs.panelOpened()

        try await wait("the reads") { self.log("reasons").count == 2 }
        try await allEnded()
        XCTAssertEqual(log("reasons").sorted(), ["openspot.panel.open", "openspot.spot.want"])
        XCTAssertEqual(log("sheeted"), [])
    }

    func testAReadAfterAChangeOfStateUsesNoYoungAnswer() async throws {
        try script(toml: "", """
        [ "$1" = show ] && printf 'frame=\\nclass=gap-inner\\n\\nbutton=go\\ntitle=Go\\nclose=false\\n'
        exit 0
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the part") { sheet.panel != nil }

        sheet.press(try XCTUnwrap(sheet.panel?.parts.first))

        try await wait("the read after the press") { self.log() == ["show", "go", "show"] }
    }

    func testAChangeDuringARunningReadReadsOnceMoreAfterIt() async throws {
        try script(toml: "", "sleep 0.2\n\(TestSpot.frame)")
        let sheet = try sheet()

        sheet.show()
        sheet.show(need: .change)

        try await wait("two reads") { self.log() == ["show", "show"] }
    }

    func testOneSlowScriptDoesNotDelayAnother() async throws {
        try script("slow", toml: "places = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "\(untilRelease)\nprintf 'item=s\\ntitle=S\\n'")
        try script("fast", toml: "places = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=f\\ntitle=F\\n'")
        _ = try scanned()

        runs.panelOpened()

        let fast = try XCTUnwrap(runs.byID["fast"])
        try await wait("the fast answer") { fast.list.shown.count == 1 }
        XCTAssertEqual(runs.byID["slow"]?.list.shown.count, 0)
    }

    func testASpotShowsItsHeaderUntilItsAnswerArrives() async throws {
        try script(toml: "detail = 'Header'\n[on]\n\"openspot.panel.open\" = true", "sleep 0.2\nprintf 'frame=\\ndetail=Answer\\n\\nfield=power\\ntype=bool\\nclass=card:flex\\nvalue=true\\n'")
        let sheet = try sheet()

        runs.panelOpened()
        XCTAssertEqual(sheet.state.subtitle, "Header")
        XCTAssertEqual(sheet.spot.kind, .list)

        try await wait("the answer") { sheet.state.subtitle == "Answer" }
        XCTAssertEqual(sheet.spot.kind, .toggle)
    }

    func testAKindThatARunTaughtStaysAfterANewScan() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", "printf 'field=power\ntype=bool\\nclass=card:flex\\nvalue=true\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        try await wait("the kind") { sheet.spot.kind == .toggle }

        _ = try scanned()

        XCTAssertEqual(sheet.spot.kind, .toggle)
        XCTAssertEqual(sheet.state.on, true)
    }

    func testAPressBeforeTheFirstAnswerWaitsForIt() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", "sleep 0.2\n\(TestSpot.frame)")
        let sheet = try sheet()
        XCTAssertTrue(sheet.awaitsAnswer)
        var kind: SpotKind?

        sheet.afterAnswer { kind = sheet.spot.kind }

        try await wait("the answer") { kind != nil }
        XCTAssertEqual(kind, .list)
        XCTAssertFalse(sheet.awaitsAnswer)
    }

    func testACallWithNoFrameReadsOnce() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", "[ \"$1\" = show ] && printf 'field=power\ntype=bool\\nclass=card:flex\\nvalue=false\\n'\n[ \"$1\" = power ] && \(TestSpot.input("value")) > '\(path("value"))'\nexit 0")
        let sheet = try sheet()
        runs.panelOpened()
        try await wait("the kind") { sheet.spot.kind == .toggle }

        sheet.pressCard()

        try await wait("the read after the call") { self.log() == ["show", "power", "show"] }
        XCTAssertEqual(try String(contentsOfFile: path("value"), encoding: .utf8), "true\n")
        try await wait("the end of each call") { sheet.calls.isEmpty }
        XCTAssertEqual(self.log().count, 3)
    }

    func testACallWithOnlyAToastReadsOnce() async throws {
        takeCalls()
        try script(toml: "", "[ \"$1\" = show ] && printf 'item=a\\ntitle=A\\n'\n[ \"$1\" = press ] && \(TestSpot.input("item")) > '\(path("item"))'\n[ \"$1\" = press ] && \(TestSpot.notify) Done\nexit 0")
        let sheet = try sheet()
        var toasts: [String] = []
        sheet.onReport = { if case .toast(let note) = $0 { toasts.append(note.words) } }
        sheet.open {}
        try await wait("the row") { sheet.list.shown.count == 1 }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the read after the call") { self.log() == ["show", "press", "show"] }
        XCTAssertEqual(toasts, ["Done"])
        XCTAssertEqual(try String(contentsOfFile: path("item"), encoding: .utf8), "a\n")
    }

    func testACallThatShowsItsStateIsNotReadAgain() async throws {
        try script(toml: "[on]\n\"openspot.panel.open\" = true", "[ \"$1\" = show ] && printf 'field=power\ntype=bool\\nclass=card:flex\\nvalue=false\\n'\n[ \"$1\" = power ] && \(TestSpot.input("value")) > '\(path("value"))'\n[ \"$1\" = power ] && printf 'field=power\ntype=bool\\nclass=card:flex\\nvalue=true\\n'\nexit 0")
        let sheet = try sheet()
        runs.panelOpened()
        try await wait("the kind") { sheet.spot.kind == .toggle }

        sheet.pressCard()
        try await wait("the call with its value") { self.log() == ["show", "power"] && (try? String(contentsOfFile: self.path("value"), encoding: .utf8)) == "true\n" }
        try await wait("the end of the call") { sheet.calls.isEmpty }

        XCTAssertEqual(log(), ["show", "power"])
        XCTAssertEqual(sheet.state.on, true)
    }

    func testAScriptWithCommandsAndNoEventsIsNotReadAfterACall() async throws {
        try script(toml: "[actions.left]\ntitle = 'Left'")
        let sheet = try sheet()

        sheet.pressCard()
        try await wait("the call") { self.log() == ["press"] && sheet.calls.isEmpty }

        XCTAssertEqual(log(), ["press"])
    }

    func testAScriptWithNoCommandsAndNoEventsIsReadAfterACall() async throws {
        try script()
        let sheet = try sheet()

        sheet.pressCard()

        try await wait("the read after the call") { self.log() == ["press", "show"] }
    }
}
