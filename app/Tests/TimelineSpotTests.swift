import XCTest
@testable import OpenspotCore

final class TimelineSpotTests: BuiltInCase {
    private var timeline: Spot {
        get throws {
            try spot("timeline")
        }
    }

    private let keptDays = "setting.keep=30 days\n"

    private var log: URL {
        root.appendingPathComponent("effects")
    }

    private var effects: [String] {
        ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    override func setUp() async throws {
        try await super.setUp()
        let real = tools.appendingPathComponent("openspot-app")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: real)
        try fake("openspot", """
        case "$1 $2" in
          "clipboard copy") printf 'clipboard copy %s|%s\\n' "$3" "$(cat)" >> '\(log.path)'; exit 0 ;;
          "timeline get") echo "$*" >> '\(log.path)'; printf 'whole of %s' "$3"; exit 0 ;;
          "clipboard paste" | "toast "* | "spot open") echo "$*" >> '\(log.path)'; exit 0 ;;
        esac
        exec '\(real.path)' "$@"
        """)
        try fake("open", "echo \"open $*\" >> '\(log.path)'")
        try FileManager.default.createSymbolicLink(at: core.appendingPathComponent("openspot.spot"), withDestinationURL: repoSpots.appendingPathComponent("openspot.spot"))
        runs.take(try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan())
    }

    @discardableResult
    private func add(_ kind: Thing.Kind, _ value: String, at: Date = Date(), title: String? = nil) throws -> String {
        try XCTUnwrap(try runs.timeline.add(Timeline.Draft(kind: kind, values: [value], title: title), of: "clipboard", at: at)).id
    }

    private func rows(_ input: String? = nil) async throws -> [SpotItem] {
        try await timeline.items(input: input ?? keptDays, timeout: 60).items
    }

    func testTheRowsShowNewestFirstUnderTheirDay() async throws {
        let now = Date()
        try add(.text, "old\nnote", at: now.addingTimeInterval(-3 * 86_400))
        try add(.url, "https://a.com", at: now.addingTimeInterval(-60))
        try add(.text, "fresh", at: now)

        let rows = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=sort:newest\n", timeout: 60).items

        XCTAssertEqual(rows.map(\.title), ["fresh", "https://a.com", "old"])
        XCTAssertEqual(rows.prefix(2).map(\.section), ["Today", "Today"])
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "EEEE, MMMM d"
        XCTAssertEqual(rows.last?.section, day.string(from: now.addingTimeInterval(-3 * 86_400)))
        XCTAssertEqual(rows.map(\.openTitle), ["Copy", "Copy", "Copy"])
        XCTAssertEqual(rows.map { $0.subtitle?.drop { $0 != "·" } }, ["· 5 characters", "· a.com", "· 2 lines"])
    }

    private var weekAgo: (at: Date, word: String, title: String) {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        let at = calendar.startOfDay(for: Date().addingTimeInterval(-20 * 86_400)).addingTimeInterval(12 * 3_600)
        let parts = calendar.dateComponents([.weekOfYear, .yearForWeekOfYear], from: at)
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "MMMM d"
        let monday = calendar.dateInterval(of: .weekOfYear, for: at)!.start
        return (at, String(format: "%d-W%02d", parts.yearForWeekOfYear!, parts.weekOfYear!), "Week of \(format.string(from: monday))")
    }

    func testTheOlderPastFoldsIntoARowForItsWeekWhosePeekListsItsEntriesAndReturnOpensThem() async throws {
        let week = weekAgo
        for minute in 0..<5 { try add(.text, "tea \(minute)", at: week.at.addingTimeInterval(Double(minute) * 60)) }
        try add(.text, "fresh")

        let rows = try await rows()
        let fold = try XCTUnwrap(rows.last)
        let peek = fold.peek.compactMap { $0.value("title") }

        XCTAssertEqual(rows.map(\.title), ["fresh", week.title])
        XCTAssertEqual(rows.map(\.section), ["Today", "Earlier"])
        XCTAssertEqual(fold.subtitle, "5 copies")
        XCTAssertEqual(peek.first, "\(week.title) · 5 entries")
        XCTAssertEqual(peek.count, 6)
        XCTAssertEqual(fold.move, .push(spot: nil, route: "span", title: week.title, replace: false, query: "on:\(week.word) "))
    }

    func testAGroupOfThreeOrFewerShowsItsRowsAndASearchOrASpanListsEachEntry() async throws {
        let week = weekAgo
        for minute in 0..<2 { try add(.text, "tea \(minute)", at: week.at.addingTimeInterval(Double(minute) * 60)) }
        for minute in 2..<6 { try add(.text, "cake \(minute)", at: week.at.addingTimeInterval(Double(minute) * 60)) }
        try add(.text, "fresh")

        let folded = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=spot:clipboard \n", timeout: 60).items
        let searched = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=tea\n", timeout: 60).items
        let span = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=on:\(week.word) \n", timeout: 60).items

        XCTAssertEqual(folded.map(\.title), ["fresh", week.title])
        XCTAssertEqual(searched.map(\.title), ["tea 1", "tea 0"])
        XCTAssertEqual(span.count, 6)
        XCTAssertEqual(span.first?.section?.isEmpty, false)
        try add(.text, "pie", at: week.at.addingTimeInterval(-86_400 * 7))
        let small = try await rows()
        XCTAssertEqual(small.last?.title, "pie")
        XCTAssertEqual(small.last?.section, "Earlier")
        XCTAssertEqual(small.last?.subtitle?.hasPrefix(Self.short(week.at.addingTimeInterval(-86_400 * 7))), true)
    }

    private static func short(_ date: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "MMM d"
        return format.string(from: date)
    }

    func testTheTitlesOfPastDaysStartNoProcessForEachDay() async throws {
        let calls = root.appendingPathComponent("dates")
        try fake("date", "echo date >> '\(calls.path)'\nexec /bin/date \"$@\"")
        let now = Date()
        for days in 2...5 { try add(.text, "day \(days)", at: now.addingTimeInterval(Double(-days) * 86_400)) }

        let rows = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=sort:newest\n", timeout: 60).items

        XCTAssertEqual(Set(rows.compactMap(\.section)).count, 4)
        XCTAssertEqual(((try? String(contentsOf: calls, encoding: .utf8)) ?? "").split(separator: "\n").count, 0)
    }

    func testAFileOfAPictureShowsAsAnImageWithItselfAsItsIcon() async throws {
        try add(.file, "/tmp/shot.png")
        try add(.file, "/tmp/notes.txt", at: Date().addingTimeInterval(1))

        let rows = try await rows()

        XCTAssertEqual(rows.map { $0.subtitle?.drop { $0 != "·" } }, ["· File", "· Image"])
        XCTAssertEqual(rows.map(\.picture), [.symbol("doc"), .image("/tmp/shot.png")])
    }

    func testAFileOfAVideoShowsAsAVideoWithItselfAsItsIcon() async throws {
        try add(.file, "/tmp/clip.mov")

        let rows = try await rows()

        XCTAssertEqual(rows.map { $0.subtitle?.drop { $0 != "·" } }, ["· Video"])
        XCTAssertEqual(rows.map(\.picture), [.image("/tmp/clip.mov")])
    }

    func testAnEntryThatGivesItsIconAndDetailShowsThemOverThoseOfItsKind() async throws {
        _ = try runs.timeline.add(Timeline.Draft(kind: .url, values: ["https://github.com/a/b/pull/12"], title: "Fix the cut", icon: "arrow.triangle.pull", detail: "Pull request #12"), of: "pulls", at: Date())

        let shown = try await rows()
        let row = try XCTUnwrap(shown.first)

        XCTAssertEqual(row.picture, .symbol("arrow.triangle.pull"))
        XCTAssertEqual(row.subtitle?.drop { $0 != "·" }, "· Pull request #12 · Pulls")
    }

    func testACopyShowsTheIconOfItsAppAndAPictureOrAColourShowsItself() async throws {
        let safari = "/Applications/Safari.app"
        for (at, kind, value) in [(0.0, Thing.Kind.text, "hello"), (1, .file, "/tmp/shot.png"), (2, .text, "#ff3b30")] {
            _ = try runs.timeline.add(Timeline.Draft(kind: kind, values: [value], app: "com.apple.Safari", icon: safari), of: "clipboard", at: Date().addingTimeInterval(at))
        }

        let rows = try await rows()

        XCTAssertEqual(rows.map(\.color), ["#ff3b30", nil, nil])
        XCTAssertEqual(rows.dropFirst().map(\.picture), [.image("/tmp/shot.png"), .file(safari)])
    }

    func testAColourShowsAsASquareOfItself() async throws {
        try add(.text, "#FF3B30")
        try add(.text, "#ff3b30 is red", at: Date().addingTimeInterval(1))
        try add(.text, "#666", at: Date().addingTimeInterval(2))

        let rows = try await rows()

        XCTAssertEqual(rows.map(\.color), ["#666666", nil, "#ff3b30"])
    }

    func testTheRowOfAnEntryWithAPeekCarriesItAndTheNextRowStaysItsOwn() async throws {
        let peek = TextBlock.blocks(in: "peek=p\n\ntext=hex\nparent=p\ntitle=#FF0000\n\nbutton=rgb\nparent=p\ntitle=Copy RGB\naction=clipboard copy --text rgb\n")
        let id = try XCTUnwrap(try runs.timeline.add(Timeline.Draft(kind: .text, values: ["#ff0000"], peek: peek), of: "clipboard", at: Date().addingTimeInterval(1))).id
        try add(.text, "plain")

        let rows = try await rows()

        XCTAssertEqual(rows.map(\.title), ["#ff0000", "plain"])
        XCTAssertEqual(rows.first?.peek.map(\.firstLine), ["peek=peek-\(id)", "text=hex", "button=rgb"])
        XCTAssertEqual(rows.first.map { PeekAct.actions(of: $0.peek).map(\.title) }, ["Copy RGB"])
        XCTAssertEqual(rows.last?.peek, [])
    }

    func testTheSpotIsTitledTimelineAndNotByItsNewestEntry() async throws {
        try add(.text, "newest")

        let shown = try await timeline.items(input: "input.openspot.event=openspot.panel.open\n" + keptDays, timeout: 60)

        XCTAssertEqual(shown.root?.value("title"), "Timeline")
        XCTAssertFalse(try timeline.triggers.events.contains(EventName.panelOpen))
    }

    func testTheSheetKeepsTheTitleOfTheSpotAndNotOfTheNewestEntry() async throws {
        try add(.text, "Screenshot 2026-11-25 at 23.32.04.png")

        let frame = try await timeline.items(input: keptDays, timeout: 60)

        XCTAssertEqual(frame.root?.value("title"), "Timeline")
        XCTAssertEqual(frame.items.first?.title, "Screenshot 2026-11-25 at 23.32.04.png")
    }

    func testAnEmptyTimelineSaysHowToFillIt() async throws {
        let rows = try await rows()

        XCTAssertEqual(rows.map(\.title), ["Copy something, and it shows here."])
    }

    func testTheListNumbersItsEntriesAndNotTheRowThatSaysItIsEmpty() async throws {
        let empty = try await timeline.items(input: keptDays, timeout: 60)
        var none = ItemList(items: empty.items)
        none.take(hotkeys: empty.hotkeys)
        XCTAssertNil(none.item(numbered: 1))

        try add(.text, "older", at: Date().addingTimeInterval(-60))
        try add(.text, "fresh")
        let full = try await timeline.items(input: keptDays, timeout: 60)
        var list = ItemList(items: full.items)
        list.take(hotkeys: full.hotkeys)

        XCTAssertEqual([1, 2].map { list.item(numbered: $0)?.title }, ["fresh", "older"])
    }

    func testTheSheetShowsAPageAndATypedWordFindsAnEntryPastIt() async throws {
        let now = Date()
        try add(.text, "needle", at: now.addingTimeInterval(-3_600))
        for index in 0..<70 { try add(.text, "filler \(index)", at: now.addingTimeInterval(Double(index))) }

        let shown = try await rows()
        let found = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=needle\n", timeout: 60).items

        XCTAssertEqual(shown.count, 60)
        XCTAssertFalse(shown.contains { $0.title == "needle" })
        XCTAssertEqual(found.map(\.title), ["needle"])
    }

    func testMoreGivesThePageAfterTheLastRowAndNothingPastTheEnd() async throws {
        let now = Date()
        for index in 0..<70 { try add(.text, "filler \(index)", at: now.addingTimeInterval(Double(index))) }
        let shown = try await rows()

        let next = try await timeline.answer("openspot.sheet.more", input: "input.openspot.after=\(shown.last?.run ?? "")\n", timeout: 60).items
        let past = try await timeline.answer("openspot.sheet.more", input: "input.openspot.after=\(next.last?.run ?? "")\n", timeout: 60).items

        XCTAssertEqual(next.map(\.title), (0..<10).reversed().map { "filler \($0)" })
        XCTAssertEqual(past, [])
    }

    func testAWordThatNoEntryHoldsSaysSo() async throws {
        try add(.text, "hello")

        let found = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=zebra\n", timeout: 60).items

        XCTAssertEqual(found.map(\.title), ["Nothing in the timeline matches “zebra”."])
    }

    func testTheWordsOfTheSearchPickTheSpotTheAgeAndTheOrder() async throws {
        let now = Date()
        try add(.text, "old tea", at: now.addingTimeInterval(-3 * 86_400))
        try add(.text, "tea", at: now.addingTimeInterval(-1))
        try add(.text, "coffee", at: now)
        try session(of: "weather")

        let spot = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=spot:weather is:session \n", timeout: 60).items
        let since = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=since:1d tea\n", timeout: 60).items
        let today = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=since:today sort:oldest\n", timeout: 60).items
        let oldest = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=tea sort:oldest\n", timeout: 60).items
        let none = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=spot:nothing\n", timeout: 60).items

        XCTAssertEqual(spot.map(\.title), ["Weather"])
        XCTAssertEqual(since.map(\.title), ["tea"])
        XCTAssertEqual(today.map(\.title), ["tea", "coffee"])
        XCTAssertEqual(oldest.map(\.title), ["old tea", "tea"])
        XCTAssertEqual(none.map(\.title), ["Nothing in the timeline matches “spot:nothing”."])
    }

    func testAWordWithAValueItDoesNotTakeSaysTheValuesItTakes() async throws {
        for (text, said) in [("sort:best ", "sort: takes newest or oldest."), ("since:soon ", "since: takes an age, such as 30m, 2h or 7d, or today.")] {
            do {
                _ = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=\(text)\n", timeout: 60)
                XCTFail("expected a failure for \(text)")
            } catch let error as SpotError {
                XCTAssertEqual(error.reason, said)
            }
        }
    }

    func testAFilterWordBeingTypedListsTheWordsItCouldBecomeAndReturnTypesOne() async throws {
        try add(.text, "tea")
        _ = try runs.timeline.add(Timeline.Draft(kind: .text, values: ["kept"], tags: ["work"]), of: "notes", at: Date())

        let spots = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=tea spot:\n", timeout: 60).items
        let sorts = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=sort:o\n", timeout: 60).items
        let done = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=spot:notes \n", timeout: 60).items

        XCTAssertEqual(spots.filter { $0.move != nil }.map(\.title), ["spot:clipboard", "spot:notes"])
        XCTAssertEqual(spots.first?.move, .query("tea spot:clipboard "))
        XCTAssertEqual(sorts.filter { $0.move != nil }.map(\.title), ["sort:oldest"])
        XCTAssertEqual(done.map(\.title), ["kept"])
    }

    func testARowHoldsOnlyTheStartOfALongText() async throws {
        try add(.text, String(repeating: "a", count: 20_000))

        let row = try await rows().first

        XCTAssertEqual(row?.fields.first { $0.key == "text" }?.value.count, Timeline.heldText)
    }

    func testReturnCopiesAnEntryOfEachKind() async throws {
        try await timeline.perform("press", input: "input.openspot.item=a\ninput.openspot.item.type=text\ninput.openspot.item.text=two\\nlines\n", timeout: 60)
        try await timeline.perform("press", input: "input.openspot.item=c\ninput.openspot.item.type=file\ninput.openspot.item.file=/tmp/kept.txt\n", timeout: 60)
        try await timeline.perform("press", input: "input.openspot.item=empty\n", timeout: 60)

        XCTAssertEqual(effects, ["timeline get a", "clipboard copy |whole of a", "toast Copied.", "clipboard copy /tmp/kept.txt|", "toast Copied."])
    }

    func testCommandReturnPastesAnEntryAndALinkToo() async throws {
        try await timeline.perform("paste", input: "input.openspot.item=a\n", timeout: 60)
        try await timeline.perform("paste", input: "input.openspot.item=b\n", timeout: 60)

        XCTAssertEqual(effects, ["timeline get a", "clipboard paste --text whole of a", "timeline get b", "clipboard paste --text whole of b"])
    }

    func testTheSheetSaysCopyOnReturnAndOffersPasteOnCommandReturnAndATextShowsAa() async throws {
        try add(.text, "hello")

        let frame = try await timeline.items(input: keptDays, timeout: 60)

        XCTAssertEqual(frame.items.map(\.openTitle), ["Copy"])
        XCTAssertEqual(frame.items.map(\.picture), [.symbol("textformat")])
        XCTAssertEqual(frame.actions.first { $0.title == "Paste" }?.key, ActionKey(text: "cmd+return"))
        XCTAssertFalse(frame.actions.contains { $0.key == ActionKey(text: "cmd+c") }, "\(frame.actions.map(\.title))")
    }

    @discardableResult
    private func session(of spot: String) throws -> String {
        var flow = Flow()
        flow.push(FlowSheet(spot: spot))
        var draft = Timeline.Draft(kind: .text, values: [spot.capitalized], title: spot.capitalized, icon: "cloud.sun")
        draft.session = SessionPlace(flow: flow, query: "")
        return try XCTUnwrap(try runs.timeline.add(draft, of: SpotsModel.sessionsSpot, at: Date())).id
    }

    func testASessionListsOnlyUnderIsSession() async throws {
        try add(.text, "hello", at: Date().addingTimeInterval(-60))
        try session(of: "weather")

        let plain = try await rows()
        let sessions = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=is:session \n", timeout: 60).items

        XCTAssertEqual(plain.map(\.title), ["hello"])
        XCTAssertEqual(sessions.map(\.title), ["Weather"])
    }

    func testASessionShowsAsAPlaceToOpenThatCoreRestoresWithNoPaste() async throws {
        let id = try session(of: "weather")

        let listed = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=is:session \n", timeout: 60).items
        let row = try XCTUnwrap(listed.first)

        XCTAssertEqual(row.title, "Weather")
        XCTAssertEqual(row.openTitle, "Open")
        XCTAssertTrue(row.subtitle?.hasSuffix(" · Session") == true, row.subtitle ?? "")
        XCTAssertEqual(row.move, .session(id))
        XCTAssertEqual(row.hides, ["paste", "pin", "unpin"])
    }

    func testPinListsTheEntryFirstUnderPinnedAndUnpinPutsItBack() async throws {
        let now = Date()
        let id = try add(.text, "keep me", at: now.addingTimeInterval(-60))
        try add(.text, "newer", at: now)

        try await timeline.perform("pin", input: "input.openspot.item=\(id)\n", timeout: 60)
        let pinned = try await rows()
        try await timeline.perform("unpin", input: "input.openspot.item=\(id)\n", timeout: 60)
        let unpinned = try await rows()

        XCTAssertEqual(pinned.map(\.title), ["keep me", "newer"])
        XCTAssertEqual(pinned.first?.section, "Pinned")
        XCTAssertEqual(pinned.first?.hides, ["pin"])
        XCTAssertEqual(unpinned.map(\.title), ["newer", "keep me"])
        XCTAssertEqual(unpinned.first?.hides, ["unpin"])
    }

    func testForgetTakesTheEntryOutAndTheToastPutsItBack() async throws {
        let id = try add(.text, "secret")

        try await timeline.perform("forget", input: "input.openspot.item=\(id)\n", timeout: 60)

        XCTAssertEqual((runs.timeline.list(Timeline.Query(), at: Date()) ?? []).count, 0)
        XCTAssertEqual(effects, ["toast --id forgot --action restore Forgot it. Click to put it back."])

        try await timeline.perform("restore", timeout: 60)

        XCTAssertEqual((runs.timeline.list(Timeline.Query(), at: Date()) ?? []).map(\.value), ["secret"])
    }

    func testAnOpenSetsTheDaysOfKeepForAndATypedWordSetsNone() async throws {
        _ = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=cafe\nsetting.keep=7 days\n", timeout: 60)
        XCTAssertEqual(runs.timeline.choices().keptDays, 30)

        _ = try await rows("setting.keep=7 days\n")

        XCTAssertEqual(runs.timeline.choices().keptDays, 7)
    }

    func testPauseKeepsNothingForAnHour() async throws {
        try await timeline.perform("pause", timeout: 60)

        let added = try runs.timeline.add(Timeline.Draft(kind: .text, values: ["hidden"]), of: "clipboard", at: Date())
        XCTAssertNil(added)

        try await timeline.perform("resume", timeout: 60)
        XCTAssertNotNil(try runs.timeline.add(Timeline.Draft(kind: .text, values: ["kept"]), of: "clipboard", at: Date()))
    }

    func testTheCommandOpensTheSheet() async throws {
        try await timeline.perform("command", input: "input.name=timeline\n", timeout: 60)

        XCTAssertEqual(effects, ["spot open openspot/timeline"])
    }

    func testTheSheetOpensWithAnEmptyFieldAndItsShortcutsOpenTheCopiesOrTheSessions() async throws {
        try await timeline.perform("copies", input: "input.name=copies\n", timeout: 60)
        try await timeline.perform("sessions", input: "input.name=sessions\n", timeout: 60)

        XCTAssertNil(try timeline.query)
        XCTAssertEqual(try timeline.actions.filter { $0.id == "copies" || $0.id == "sessions" }.map(\.title), ["Clipboard History", "Recent Sessions"])
        XCTAssertEqual(effects, ["spot open openspot/timeline --query spot:clipboard ", "spot open openspot/timeline --query is:session "])
    }

    func testNoCopyUnderTheWordOfTheCopiesSaysHowToFillIt() async throws {
        let rows = try await timeline.answer("openspot.sheet.text", input: "input.openspot.value=spot:clipboard \n", timeout: 60).items

        XCTAssertEqual(rows.map(\.title), ["Copy something, and it shows here."])
    }

    private var finder: Spot {
        get throws {
            try spot("timeline-search")
        }
    }

    func testTheSearchShowsNoEntryWhileShowInSearchIsOff() async throws {
        try add(.text, "cafe latte")

        let rows = try await finder.items(query: "cafe", timeout: 60).items

        XCTAssertEqual(rows, [])
    }

    func testAKeyStartsNoProcessWhileShowInSearchIsOff() async throws {
        runs.api = CommandAPI(mac: Mac(), places: .test(TestEnvironment.values), app: app, runs: runs)
        let programs = try countPrograms()
        try add(.text, "cafe latte")
        let message = ShowEvent.typed("cafe", inSheet: false).message()

        let answer = try await runs.answer(of: finder, message.handler, input: message.text, limit: 60)

        XCTAssertEqual(Frame(text: answer, kinds: try finder.kinds).items, [])
        XCTAssertEqual(programs(), [])
    }

    func testTheSearchAsksTheTimelineForThreeEntriesWithThePartsOfTheDayOfItsSettings() async throws {
        try file.change {
            $0.set(setting: "in-search", of: "openspot/timeline", to: "true")
            $0.set(setting: "morning", of: "openspot/timeline", to: "8:00")
        }
        let programs = try countPrograms()
        try add(.text, "cafe latte")

        _ = try await finder.items(query: "cafe", timeout: 60)

        XCTAssertTrue(programs().contains("openspot timeline list --all --limit 3 --fold 6h --parts 8,12,17 --search cafe"), "\(programs())")
    }

    func testTheSearchShowsTheThreeNewestEntriesThatHoldTheWords() async throws {
        try file.change { $0.set(setting: "in-search", of: "openspot/timeline", to: "true") }
        let now = Date()
        for index in 0..<4 { try add(.text, "cafe \(index)\nsecond line", at: now.addingTimeInterval(Double(index))) }
        try add(.url, "https://tea.com", at: now.addingTimeInterval(10))

        let rows = try await finder.items(query: "cafe", timeout: 60).items

        XCTAssertEqual(rows.map(\.title), ["cafe 3", "cafe 2", "cafe 1"])
        XCTAssertEqual(rows.first?.subtitle?.hasPrefix("Timeline · "), true)
        XCTAssertEqual(rows.first?.subtitle?.hasSuffix(" · 2 lines"), true)
        XCTAssertEqual(rows.first.flatMap(Thing.init(row:)), Thing(text: "cafe 3\nsecond line", title: "cafe 3", icon: rows.first?.picture))
        XCTAssertEqual(rows.first?.openTitle, "Copy")
    }

    func testTheSearchShowsAColourAsASquareOfItself() async throws {
        try file.change { $0.set(setting: "in-search", of: "openspot/timeline", to: "true") }
        try add(.text, "#666")

        let rows = try await finder.items(query: "#666", timeout: 60).items

        XCTAssertEqual(rows.map(\.color), ["#666666"])
    }

    func testTheSearchShowsACopiedImageWithItselfAsItsIcon() async throws {
        try file.change { $0.set(setting: "in-search", of: "openspot/timeline", to: "true") }
        try add(.file, "/tmp/cafe.png")

        let rows = try await finder.items(query: "cafe", timeout: 60).items

        XCTAssertEqual(rows.map(\.picture), [.image("/tmp/cafe.png")])
        XCTAssertEqual(rows.first?.file, "/tmp/cafe.png")
    }

    func testReturnOnARowOfTheSearchCopiesItsEntry() async throws {
        try await finder.perform("press", input: "input.openspot.item=a\ninput.openspot.item.type=text\n", timeout: 60)

        XCTAssertEqual(effects, ["timeline get a", "clipboard copy |whole of a", "toast Copied."])
    }
}
