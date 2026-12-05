import XCTest
@testable import OpenspotCore

final class AgendaExampleTests: RepoSpotsCase {
    private var now = Date()

    override func setUp() async throws {
        try await super.setUp()
        now = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 11, hour: 12)))
    }

    private func iso(_ seconds: TimeInterval) -> String {
        let format = ISO8601DateFormatter()
        format.timeZone = .current
        return format.string(from: now.addingTimeInterval(seconds))
    }

    private func fakeOpenspot(in folder: URL) throws {
        let path = folder.path
        try """
        #!/bin/sh
        input=$(cat)
        printf 'act|%s|%s\\n' "$*" "$input" >> '\(path)/calls'
        key=$3
        [ "$3" = --spot ] && key=$5
        case "$1 $2" in
          'setting get') cat "\(path)/setting-$key" 2>/dev/null ;;
          'setting set') if [ $# -ge 4 ]; then printf '%s' "$4" > "\(path)/setting-$3"; else rm -f "\(path)/setting-$3"; fi ;;
          'calendar events') cat '\(path)/events' ;;
          'reminders due') cat '\(path)/reminders' ;;
          'calendar calendars') cat '\(path)/calendars' ;;
          'reminders lists') cat '\(path)/lists' ;;
          'reminders move') id=$3; shift 3; [ "$1" = --dry-run ] && shift; [ "$*" != banana ] || exit 1; printf 'item=%s\ntitle=Call mom\ndetail=At %s · Family\n' "$id" "$*" ;;
          'reminders add') if [ "$3" = --dry-run ]; then cat '\(path)/dry-reminder'; else cat '\(path)/added-reminder'; fi ;;
          'calendar add') if [ "$3" = --dry-run ]; then cat '\(path)/dry-event' 2>/dev/null || exit 1; else cat '\(path)/added-event'; fi ;;
        esac

        """.writeScript(to: folder.appendingPathComponent("tools/openspot"))
        try "#!/bin/sh\nexec /bin/date -r \(Int(now.timeIntervalSince1970)) \"$@\"\n".writeScript(to: folder.appendingPathComponent("tools/date"))
        let files = [
            "events": """
            item=event:A/1
            title=Holiday
            detail=All day · Home
            icon=calendar
            allday=true
            start=\(iso(-3600))
            end=\(iso(80_000))

            item=event:B/2
            title=Standup
            detail=Soon · Work
            icon=video
            color=#1BADF8
            start=\(iso(720))
            end=\(iso(1650))
            meeting=https://meet.google.com/abc-defg-hij

            item=event:C/3
            title=Design review
            detail=Later · Work
            icon=calendar
            start=\(iso(7200))
            end=\(iso(9000))

            """,
            "reminders": """
            item=reminder:R1
            title=Call mom
            detail=Late · Yesterday 18:00 · Family
            icon=circle
            tone=bad
            done=false

            item=reminder:R2
            title=Take pills
            detail=Done · Family
            icon=checkmark.circle.fill
            done=true

            item=reminder:R3
            title=Water the plants
            detail=18:00 · Family
            icon=circle
            done=false

            item=reminder:R4
            title=Pay rent
            detail=Tomorrow · Family
            icon=circle
            done=false

            """,
            "calendars": "item=A8E2\ntitle=Work\ndetail=iCloud\n\nitem=B1\ntitle=Home\ndetail=On My Mac\n\n",
            "lists": "item=7D10\ntitle=Family\ndetail=iCloud\n\n",
            "dry-reminder": "item=reminder:new\ntitle=Call Ana\ndetail=Tomorrow 09:00 · Family\n",
            "added-reminder": "item=reminder:R9\ntitle=Call Ana\ndetail=Tomorrow 09:00 · Family\n"
        ]
        for (name, text) in files {
            try text.write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
    }

    @MainActor
    private static func wait(_ what: String, until condition: () -> Bool) async throws {
        for _ in 0..<6000 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("waited for \(what)")
    }

    private func calls(in folder: URL) throws -> [String] {
        try read("calls", in: folder).split(separator: "\n").map(String.init)
    }

    func testTheMenuBarShowsTheNextEventAndTheSmallerCardsSayWhatIsNextWithItsTitle() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            let output = try await agenda.items(timeout: 30)

            let next = try XCTUnwrap(output.face.parts.first { $0.id == "next" })
            XCTAssertEqual(next.number?.text, "in 12 min")
            XCTAssertEqual(next.title, "Standup")
            XCTAssertEqual(next.color, PartColor(text: "#1BADF8"))
            XCTAssertEqual(output.face.shown(in: [.bar]).filter { ["head", "next", "list", "at"].contains($0) }, ["head", "next"])
            XCTAssertEqual(output.face.shown(in: Style.Variant.card(.small)), ["sum", "at"])
            XCTAssertEqual(output.face.shown(in: Style.Variant.card(.wide)), ["sum", "at-more"])
            let at = try XCTUnwrap(output.face.parts.first { $0.id == "at" })
            let more = try XCTUnwrap(output.face.parts.first { $0.id == "at-more" })
            let time = DateFormatter()
            time.dateFormat = "HH:mm"
            XCTAssertEqual([at.number?.text, at.title], ["12 min", "Standup"])
            XCTAssertEqual([more.number?.text, more.title], ["in 12 min", "Standup · until \(time.string(from: self.now.addingTimeInterval(1650)))"])
            XCTAssertEqual(output.errors, [])
            let calls = try self.calls(in: folder)
            XCTAssertEqual(calls.map { $0.split(separator: "|", omittingEmptySubsequences: false)[1] }, [
                "calendar events --days 3", "reminders due --days 3"
            ])
            XCTAssertTrue(calls.allSatisfy { $0.hasSuffix("|") }, "a call took stdin: \(calls)")
        }
    }

    func testEachCardSizeListsItsOwnCountOfWholeRowsTodayFirstAndALaterDaySaysItsDayInItsTime() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            try """
            item=event:A/1
            title=Holiday
            allday=true
            start=\(self.iso(-60))
            end=\(self.iso(60))
            color=#63DA38

            item=event:B/2
            title=Standup
            value=true
            start=\(self.iso(-60))
            end=\(self.iso(600))
            color=#1BADF8

            item=event:C/3
            title=Lunch
            start=\(self.iso(86_400))
            end=\(self.iso(90_000))
            color=#C643FC

            item=event:D/4
            title=Dentist
            start=\(self.iso(172_800))
            end=\(self.iso(176_400))

            item=event:E/5
            title=Gym
            start=\(self.iso(180_000))
            end=\(self.iso(183_600))

            """.write(to: folder.appendingPathComponent("events"), atomically: true, encoding: .utf8)
            try """
            item=reminder:R1
            title=Call mom
            due=\(self.iso(-86_400))
            color=#FF9500
            tone=bad
            done=false

            item=reminder:R2
            title=Take pills
            due=\(self.iso(-60))
            done=true

            """.write(to: folder.appendingPathComponent("reminders"), atomically: true, encoding: .utf8)
            let time = DateFormatter()
            time.dateFormat = "HH:mm"

            let face = try await agenda.items(timeout: 30).face
            let part = { (id: String) in face.parts.first { $0.id == id } }

            XCTAssertEqual([part("row1-time")?.title, part("row1-title")?.title], ["All day", "Holiday"])
            XCTAssertEqual(face.color(of: "row1-bar"), .hex(0x63DA38))
            XCTAssertEqual(part("row2-time")?.title, "Late")
            XCTAssertEqual(face.node("R1")?.parent, "row2")
            XCTAssertEqual(face.color(of: "R1"), .hex(0xFF9500))
            XCTAssertEqual([part("row3-time")?.title, part("row3-title")?.title], ["Now", "Standup"])
            let day = DateFormatter()
            day.locale = Locale(identifier: "en_US_POSIX")
            day.dateFormat = "EEE HH:mm"
            XCTAssertEqual([part("row4-time")?.title, part("row4-title")?.title], [day.string(from: self.now.addingTimeInterval(86_400)), "Lunch"])
            XCTAssertEqual(part("row5-title")?.title, "Dentist")
            XCTAssertNil(face.node("row6"))
            XCTAssertEqual(part("next")?.number?.text, "Now")
            XCTAssertEqual(part("next")?.title, "Standup")
            XCTAssertEqual(part("at")?.number?.text, "Now")
            XCTAssertNil(face.node("R2"))
            XCTAssertEqual(face.faults, [])
            XCTAssertEqual(face.rows(on: .large), ["row1", "row2", "row3", "row4", "row5"])
            XCTAssertEqual(face.rows(on: .square), ["row1", "row2", "row4"], "the square card leaves out the row its head shows")
            XCTAssertEqual(face.rows(on: .strip), ["row1", "row2"])
            XCTAssertEqual(face.rows(on: .wide), [])
            XCTAssertEqual(face.rows(on: .small), [])
            XCTAssertTrue(face.shown(in: Style.Variant.card(.large)).contains("row1-time"))
            XCTAssertNil(face.node("row2-bar"))

            try "item=event:C/3\ntitle=Lunch\nstart=\(self.iso(86_400))\nend=\(self.iso(90_000))\n".write(to: folder.appendingPathComponent("events"), atomically: true, encoding: .utf8)
            try "".write(to: folder.appendingPathComponent("reminders"), atomically: true, encoding: .utf8)
            let tomorrow = try await agenda.items(timeout: 30).face

            XCTAssertEqual(tomorrow.parts.first { $0.id == "row1-title" }?.title, "Lunch")
            XCTAssertEqual(tomorrow.parts.first { $0.id == "at" }?.number?.text, "Free")
            XCTAssertEqual(tomorrow.parts.first { $0.id == "at-more" }?.title, "Nothing else today · Tomorrow \(time.string(from: self.now.addingTimeInterval(86_400)))")
        }
    }

    func testWithOpenRemindersAndNoEventWithinTheHourTheSmallerCardsCountTheTasksLeftToday() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            try "item=event:C/3\ntitle=Review\nstart=\(self.iso(7200))\nend=\(self.iso(9000))\n".write(to: folder.appendingPathComponent("events"), atomically: true, encoding: .utf8)

            let face = try await agenda.items(timeout: 30).face

            XCTAssertEqual(face.parts.first { $0.id == "at" }?.number?.text, "3 tasks")
            XCTAssertEqual(face.parts.first { $0.id == "at" }?.title, "Call mom")
            XCTAssertEqual(face.parts.first { $0.id == "at-more" }?.title, "Call mom · Late")
        }
    }

    func testAnEventShowsItsSpanOnTheFourCellCardsAndOnNowItsTimeIsARedChipThatSaysUntilItsEnd() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            let idle = try await agenda.items(timeout: 30).face

            XCTAssertNil(idle.node("now"))
            let time = DateFormatter()
            time.dateFormat = "HH:mm"
            let standup = try XCTUnwrap(idle.row(titled: "Standup"))
            XCTAssertEqual(idle.node("\(standup)-span")?.title, "\(time.string(from: self.now.addingTimeInterval(720)))–\(time.string(from: self.now.addingTimeInterval(1650)))")
            XCTAssertEqual(idle.node("\(standup)-time")?.title, time.string(from: self.now.addingTimeInterval(720)))

            try """
            item=event:B/2
            title=Standup
            value=true
            start=\(self.iso(-60))
            end=\(self.iso(600))
            color=#1BADF8

            item=event:C/3
            title=Design review
            start=\(self.iso(7200))
            end=\(self.iso(9000))

            """.write(to: folder.appendingPathComponent("events"), atomically: true, encoding: .utf8)
            let busy = try await agenda.items(timeout: 30).face
            let row = try XCTUnwrap(busy.row(titled: "Standup"))

            XCTAssertNil(busy.color(of: row))
            XCTAssertEqual(busy.node("\(row)-time")?.style.fill, .bad)
            XCTAssertEqual(busy.node("\(row)-span")?.style.fill, .bad)
            XCTAssertEqual(busy.node("\(row)-span")?.title, "until \(time.string(from: self.now.addingTimeInterval(600)))")
            XCTAssertEqual(busy.node("\(row)-time")?.title, "Now")
        }
    }

    func testARowJoinsItsCallWhileTheCallIsOnOrStartsWithinTenMinutes() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            let event = { (id: String, start: TimeInterval, meeting: String?) in
                "item=event:\(id)\ntitle=\(id)\nstart=\(self.iso(start))\nend=\(self.iso(start + 1800))\n" + (start < 0 ? "value=true\n" : "") + (meeting.map { "meeting=\($0)\n" } ?? "") + "\n"
            }
            try [event("On", -60, "https://meet.google.com/on"), event("Plain", -30, nil), event("Soon", 300, "https://zoom.us/j/soon"), event("Later", 1200, "https://meet.google.com/later")]
                .joined().write(to: folder.appendingPathComponent("events"), atomically: true, encoding: .utf8)
            try "".write(to: folder.appendingPathComponent("reminders"), atomically: true, encoding: .utf8)

            let face = try await agenda.items(timeout: 30).face
            let joins = face.parts.filter { $0.id.hasPrefix("join:") }
            try await agenda.perform("join:event:Soon", timeout: 30)

            XCTAssertEqual(joins.map(\.id), ["join:event:On", "join:event:Soon"])
            XCTAssertEqual(face.node("join:event:On")?.parent, "row1")
            XCTAssertEqual(face.node("join:event:Soon")?.parent, "row3")
            XCTAssertEqual(face.faults, [])
            XCTAssertEqual(try self.read("opened", in: folder), "https://zoom.us/j/soon\n")
        }
    }

    func testACalendarOrAReminderChangeShowsTheCardAgainAndNoClockRunsIt() async throws {
        let agenda = try spot(named: "Agenda")
        XCTAssertNil(agenda.triggers.every)
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            for event in [EventName.calendarChange, EventName.remindersChange] {
                XCTAssertTrue(agenda.triggers.events.contains(event), event)

                let output = try await Self.answer(of: agenda, event, input: "")

                XCTAssertEqual(output.face.parts.first { $0.id == "next" }?.title, "Standup", event)
            }
        }
    }

    func testTheRowsShowEachReminderAsItIsAndGiveEachRowTheActionsThatFitIt() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            let output = try await agenda.items(timeout: 30)
            let items = Dictionary(uniqueKeysWithValues: output.items.map { ($0.run, $0) })

            XCTAssertEqual(output.items.map(\.run), ["event:A/1", "reminder:R1", "reminder:R2", "reminder:R3", "reminder:R4", "event:B/2", "event:C/3"])
            XCTAssertEqual(items["event:B/2"]?.hides, ["tick", "untick", "snooze", "move"])
            XCTAssertEqual(items["event:C/3"]?.hides, ["tick", "untick", "snooze", "move", "join"])
            XCTAssertEqual(items["reminder:R1"]?.hides, ["join", "untick"])
            XCTAssertEqual(items["reminder:R2"]?.hides, ["join", "tick", "snooze", "move"])
            XCTAssertEqual(items["reminder:R3"]?.hides, ["join", "untick"])
            XCTAssertEqual(items["reminder:R2"]?.symbol, "checkmark.circle.fill")
            XCTAssertEqual(items["reminder:R2"]?.title, "Take pills")
            XCTAssertEqual(output.errors, [])
            XCTAssertEqual(output.actions.map(\.id), ["join", "tick", "untick", "snooze", "move", "calendars"])
            XCTAssertEqual(output.actions.map(\.title), ["Join call", "Mark as done", "Mark as not done", "Snooze for an hour", "Change date…", "Choose calendars"])
            XCTAssertEqual(output.openTitle, "Open")
        }
    }

    func testTheSheetListsEventsAndRemindersTogetherByTimeWithAnUndatedReminderAtTheTopOfToday() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            try "item=event:L/1\ntitle=Late call\nstart=\(self.iso(7200))\nend=\(self.iso(9000))\n\nitem=event:S/1\ntitle=Soon\nstart=\(self.iso(600))\nend=\(self.iso(1200))\n\n"
                .write(to: folder.appendingPathComponent("events"), atomically: true, encoding: .utf8)
            try "item=reminder:D\ntitle=Due\ndue=\(self.iso(3600))\ndone=false\n\nitem=reminder:U\ntitle=Undated\ndone=false\n\n"
                .write(to: folder.appendingPathComponent("reminders"), atomically: true, encoding: .utf8)

            let output = try await agenda.items(timeout: 30)

            XCTAssertEqual(output.items.map(\.run), ["reminder:U", "event:S/1", "reminder:D", "event:L/1"])
        }
    }

    func testATypedTextOffersToAddItAndKeepsTheRowsThatMatch() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            let reminderOnly = try await agenda.answer("openspot.sheet.text", input: "input.openspot.value=call\n", timeout: 30)
            try "item=event:new\ntitle=Call Ana\ndetail=Tomorrow 09:00–10:00 · Work\n".write(to: folder.appendingPathComponent("dry-event"), atomically: true, encoding: .utf8)
            let both = try await agenda.answer("openspot.sheet.text", input: "input.openspot.value=call\n", timeout: 30)

            XCTAssertEqual(reminderOnly.items.map(\.run), ["add-reminder", "reminder:R1"])
            XCTAssertEqual(reminderOnly.items.first?.title, "Add reminder")
            XCTAssertEqual(reminderOnly.items.first?.hides, ["join", "tick", "snooze", "move"])
            XCTAssertEqual(reminderOnly.items.first?.subtitle, "Call Ana · Tomorrow 09:00 · Family")
            XCTAssertEqual(both.items.map(\.run), ["add-reminder", "add-event", "reminder:R1"])
            XCTAssertEqual(both.items[1].subtitle, "Call Ana · Tomorrow 09:00–10:00 · Work")
            XCTAssertTrue(try self.calls(in: folder).contains { $0.hasSuffix("|reminders add --dry-run call|") })
        }
    }

    func testATypedTextFindsEachRowThatShowsItAndAnyFormOfIt() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            let work = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, "openspot.sheet.text", input: "input.openspot.value=WORK\n", limit: 30)
            let family = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, "openspot.sheet.text", input: "input.openspot.value=ауфьшдн\ninput.openspot.alt=family\n", limit: 30)

            XCTAssertEqual(Frame(text: work).items.map(\.run), ["add-reminder", "event:B/2", "event:C/3"])
            XCTAssertEqual(Frame(text: family).items.map(\.run), ["add-reminder", "reminder:R1", "reminder:R2", "reminder:R3", "reminder:R4"])
        }
    }

    func testEachFormMatchesAsAWholeLine() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            let output = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, "openspot.sheet.text", input: "input.openspot.value=qqq\ninput.openspot.alt=mom call\ninput.openspot.alt=standup\n", limit: 30)

            XCTAssertEqual(Frame(text: output).items.map(\.run).filter { $0.contains(":") }, ["event:B/2"])
        }
    }

    func testTextTypedInTheOpenSheetShowsTheRowsThatMatch() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            let rows = try await Self.rows(of: agenda, after: "call")

            XCTAssertEqual(rows, ["add-reminder", "reminder:R1"])
        }
    }

    @MainActor
    private static func rows(of spot: Spot, after text: String) async throws -> [String] {
        let runs = SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers)
        defer { runs.quit() }
        let sheet = runs.sheet(for: spot)
        sheet.open {}
        try await wait("the first rows") { !sheet.list.shown.isEmpty && !sheet.isShowing }
        sheet.search(text)
        try await wait("the answer to the text") { !sheet.list.isWaiting }
        return sheet.list.shown.map(\.run)
    }

    func testPickingAnAddRowAddsTheTextOfTheFieldAndSaysSo() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            try await agenda.perform("press", input: "input.openspot.item=add-reminder\ninput.openspot.item.data.words=Call Ana tomorrow 9am\n", timeout: 30)

            XCTAssertTrue(try self.calls(in: folder).contains("act|reminders add Call Ana tomorrow 9am|"))
            XCTAssertTrue(try self.calls(in: folder).contains("act|toast Added Call Ana.|"))
        }
    }

    func testRemindPreviewsTheReminderOfTheWordsAroundItAndItsCommandAddsIt() async throws {
        let agenda = try spot(named: "Agenda")
        XCTAssertEqual(agenda.triggers.commands, ["remind"])
        var matches = AnswerMatches()
        let pattern = try XCTUnwrap(agenda.triggers.search)
        XCTAssertEqual(["Call Ana tomorrow 9am /remind", "/remind Call Ana", "Call /reminders", "Call Ana"].map { matches.matches(pattern, $0) }, [true, true, false, false])
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            let preview = try await agenda.answer("search", input: "input.openspot.query=Call Ana tomorrow /remind 9am\n", timeout: 30)

            XCTAssertEqual(preview.items.map(\.run), ["add-reminder"])
            XCTAssertEqual(preview.items.first?.title, "Call Ana")
            XCTAssertEqual(preview.items.first?.subtitle, "Tomorrow 09:00 · Family")
            XCTAssertEqual(preview.items.first?.fields.first { $0.key == "data.words" }?.value, "Call Ana tomorrow 9am")
            XCTAssertTrue(try self.calls(in: folder).contains("act|reminders add --dry-run Call Ana tomorrow 9am|"))

            try await agenda.perform("command", input: "input.openspot.name=remind\ninput.openspot.text=Call Ana tomorrow 9am\n", timeout: 30)

            XCTAssertTrue(try self.calls(in: folder).contains("act|reminders add Call Ana tomorrow 9am|"))
            XCTAssertTrue(try self.calls(in: folder).contains("act|toast Added Call Ana.|"))
        }
    }

    func testTheTickActionOfARowOrATickOnTheCardMarksTheReminderWhoseIdTheListPrinted() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            let output = try await agenda.items(timeout: 30)
            let row = try XCTUnwrap(output.items.first { $0.title == "Call mom" }?.run)
            let card = try XCTUnwrap(output.face.parts.first { $0.isTick && $0.title == "Water the plants" }?.id)
            let done = try XCTUnwrap(output.items.first { $0.title == "Take pills" }?.run)

            try await agenda.perform("tick", input: "input.openspot.item=\(row)\ninput.openspot.item.data.done=false\n", timeout: 30)
            try await agenda.perform(card, input: "input.openspot.value=true\n", timeout: 30)
            try await agenda.perform("untick", input: "input.openspot.item=\(done)\ninput.openspot.item.data.done=true\n", timeout: 30)

            let marks = try self.calls(in: folder).filter { $0.contains("reminders done") }
            XCTAssertEqual(try self.calls(in: folder).filter { $0.contains("reminders due") }.count, 1)
            XCTAssertEqual(marks, ["act|reminders done reminder:R1 true|", "act|reminders done reminder:R3 true|", "act|reminders done reminder:R2 false|"])
        }
    }

    func testSnoozeMovesTheReminderAnHourFromNowAndSaysWhenItComesBack() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            try await agenda.perform("snooze", input: "input.openspot.item=reminder:R1\n", timeout: 30)

            XCTAssertTrue(try self.calls(in: folder).contains("act|reminders move reminder:R1 in an hour|"))
            XCTAssertTrue(try self.calls(in: folder).contains("act|toast Moved Call mom to At in an hour.|"))
        }
    }

    func testChangeDateOpensAPageOfTimesThatPreviewTheMoveAndAPickMovesTheReminderAndGoesBack() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            try await agenda.perform("move", input: "input.openspot.item=reminder:R1\ninput.openspot.item.data.title=Call mom\n", timeout: 30)
            let page = try await agenda.answer("show", input: "input.openspot.route=move/reminder:R1\n", timeout: 30)
            let typed = try await agenda.answer("openspot.sheet.text", input: "input.openspot.route=move/reminder:R1\ninput.openspot.value=fri 9:00\n", timeout: 30)
            let unread = try await agenda.answer("openspot.sheet.text", input: "input.openspot.route=move/reminder:R1\ninput.openspot.value=banana\n", timeout: 30)
            try await agenda.perform("press", input: "input.openspot.route=move/reminder:R1\ninput.openspot.item=to-evening\ninput.openspot.item.data.words=evening\n", timeout: 30)

            let calls = try self.calls(in: folder)
            XCTAssertTrue(calls.contains("act|route push move/reminder:R1 --title Call mom|"))
            XCTAssertEqual(page.items.map(\.title), ["In an hour", "This evening", "Tomorrow", "This weekend", "Next week"])
            XCTAssertEqual(page.items.map(\.subtitle), ["At in an hour", "At evening", "At tomorrow", "At weekend", "At next week"])
            XCTAssertEqual(typed.items.map(\.title), ["fri 9:00"])
            XCTAssertEqual(typed.items.first?.subtitle, "At fri 9:00")
            XCTAssertEqual(unread.items.map(\.run), [])
            XCTAssertTrue(calls.contains("act|reminders move reminder:R1 evening|"))
            XCTAssertTrue(calls.contains("act|toast Moved Call mom to At evening.|"))
            XCTAssertTrue(calls.contains("act|route back|"))
            XCTAssertFalse(calls.contains { $0.contains("reminders show") })
        }
    }

    func testEnterOpensAnEventInCalendarAndAReminderInRemindersAndJoinOpensTheCall() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)

            try await agenda.perform("press", input: "input.openspot.item=event:B/2\n", timeout: 30)
            try await agenda.perform("press", input: "input.openspot.item=reminder:R1\n", timeout: 30)
            try await agenda.perform("join", input: "input.openspot.item=event:B/2\ninput.openspot.item.data.meeting=https://meet.google.com/abc-defg-hij\n", timeout: 30)

            let opens = try self.calls(in: folder).filter { $0.contains(" show ") }
            XCTAssertEqual(opens, ["act|calendar show event:B/2|", "act|reminders show reminder:R1|"])
            XCTAssertEqual(try self.read("opened", in: folder), "https://meet.google.com/abc-defg-hij\n")
            XCTAssertFalse(try self.calls(in: folder).contains { $0.contains("calendar events") })
        }
    }

    func testWithNoLeaveTheSheetOffersToAskAndAPickAsksOutsideARead() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            for name in ["events", "reminders"] {
                try "status=unasked\n".write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
            }

            let output = try await agenda.items(timeout: 30)
            try await agenda.perform("press", input: "input.openspot.item=allow-calendar\n", timeout: 30)

            XCTAssertEqual(output.items.map(\.run), ["allow-calendar", "allow-reminders"])
            XCTAssertEqual(output.face.parts.first { $0.id == "next" }?.number?.text, "Allow")
            XCTAssertTrue(try self.calls(in: folder).contains("act|calendar events|"))
        }
    }

    func testAgendaHidesTheCalendarsAndListsOfItsCalendarsSetting() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            _ = try await agenda.items(input: "setting.calendars=A8E2 7D10\n", timeout: 30)

            XCTAssertEqual(try self.calls(in: folder).map { $0.split(separator: "|", omittingEmptySubsequences: false)[1] }, [
                "calendar events --days 3 --all --hide A8E2 --hide 7D10", "reminders due --days 3 --hide A8E2 --hide 7D10"
            ])
        }
    }

    func testUntilThePersonPicksAgendaShowsWhatOpenspotShowsAndAPickShowsAHiddenCalendarAgain() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            try "item=A8E2\ntitle=Work\ndetail=iCloud\n\nitem=H1\ntitle=Holidays\ndetail=Other\nhidden=true\n\nitem=BD\ntitle=Birthdays\ndetail=Other\nhidden=true\n\nitem=RM\ntitle=Room 5\ndetail=Work\nhidden=true\n\n"
                .write(to: folder.appendingPathComponent("calendars"), atomically: true, encoding: .utf8)
            let kept = { (try? self.read("setting-calendars", in: folder)).map { "setting.calendars=\($0)\n" } ?? "" }
            let reads = { try self.calls(in: folder).map { $0.split(separator: "|", omittingEmptySubsequences: false)[1] }.filter { $0.hasPrefix("calendar events") } }

            _ = try await agenda.items(timeout: 30)
            let form = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, "calendars", input: kept(), limit: 30)
            _ = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, "calendars", input: "input.calendars=H1\n" + kept(), limit: 30)
            let oneShown = try self.read("setting-calendars", in: folder)
            _ = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, "calendars", input: "input.calendars=BD\n" + kept(), limit: 30)
            let allShown = try self.read("setting-calendars", in: folder)
            _ = try await agenda.items(input: kept(), timeout: 30)

            XCTAssertEqual(ItemForm(output: Frame(text: form))?.soleChoice?.picks, ["A8E2", "7D10"])
            XCTAssertEqual(oneShown, "BD RM")
            XCTAssertEqual(allShown, "RM")
            XCTAssertEqual(try reads(), ["calendar events --days 3", "calendar events --days 3 --all --hide RM"])
        }
    }

    func testTheCalendarsSettingPicksEachShownCalendarAndListAndAPickHidesOrShowsOne() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            try "B1".write(to: folder.appendingPathComponent("setting-calendars"), atomically: true, encoding: .utf8)
            let calendars = "calendars"

            let kept = { (try? self.read("setting-calendars", in: folder)).map { "setting.calendars=\($0)\n" } ?? "" }
            let first = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, calendars, input: kept(), limit: 30)
            let form = try XCTUnwrap(ItemForm(output: Frame(text: first)))
            let choice = try XCTUnwrap(form.soleChoice)
            XCTAssertEqual(agenda.settings.map(\.id), ["calendars"])
            XCTAssertEqual(agenda.settings.first?.icon, "calendar")
            XCTAssertEqual(choice.options.map(\.id), ["A8E2", "B1", "7D10"])
            XCTAssertEqual(choice.options.map(\.title), ["Work · iCloud", "Home · On My Mac", "Family · iCloud"])
            XCTAssertEqual(choice.options.map(\.icon), [.symbol("calendar"), .symbol("calendar"), .symbol("list.bullet")])
            XCTAssertEqual(choice.picks, ["A8E2", "7D10"])

            let after = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, calendars, input: "input.calendars=7D10\n" + kept(), limit: 30)
            XCTAssertEqual(try self.read("setting-calendars", in: folder), "B1 7D10")
            XCTAssertEqual(ItemForm(output: Frame(text: after))?.soleChoice?.picks, ["A8E2"])
            _ = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, calendars, input: "input.calendars=B1\n" + kept(), limit: 30)
            XCTAssertEqual(try self.read("setting-calendars", in: folder), "7D10")
            _ = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, calendars, input: "input.calendars=7D10\n" + kept(), limit: 30)
            XCTAssertEqual(try self.read("setting-calendars", in: folder), "none")
        }
    }

    func testSelectAllInTheCalendarsSettingShowsEachCalendarAndListAndDeselectAllHidesThem() async throws {
        let agenda = try spot(named: "Agenda")
        try await withPrivateHome { folder in
            try self.fakeOpenspot(in: folder)
            try "B1 7D10".write(to: folder.appendingPathComponent("setting-calendars"), atomically: true, encoding: .utf8)
            let calendars = "calendars"
            let first = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, calendars, input: "setting.calendars=B1 7D10\n", limit: 30)
            let form = try XCTUnwrap(ItemForm(output: Frame(text: first)))
            let all = try XCTUnwrap(FormDraft(form: form).togglingAll())

            let after = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, calendars, input: (Message(calendars, inputs: all.inputs).text ?? "") + "setting.calendars=B1 7D10\n", limit: 30)

            XCTAssertEqual(all.values["calendars"], "B1\n7D10")
            XCTAssertEqual(try self.read("setting-calendars", in: folder), "none")
            XCTAssertEqual(ItemForm(output: Frame(text: after))?.soleChoice?.picks, ["A8E2", "B1", "7D10"])
            let shown = try XCTUnwrap(ItemForm(output: Frame(text: after)))
            XCTAssertTrue(FormDraft(form: shown).picksAll)
            let none = try XCTUnwrap(FormDraft(form: shown).togglingAll())

            let cleared = try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: agenda, calendars, input: (Message(calendars, inputs: none.inputs).text ?? "") + "setting.calendars=none\n", limit: 30)

            XCTAssertEqual(Set(try self.read("setting-calendars", in: folder).split(separator: " ").map(String.init)), ["A8E2", "B1", "7D10"])
            XCTAssertEqual(ItemForm(output: Frame(text: cleared))?.soleChoice?.picks, [])
        }
    }
}

private extension ViewTree {
    func row(titled title: String) -> String? {
        order.first { $0.range(of: "^row[0-9]+$", options: .regularExpression) != nil && node("\($0)-title")?.title == title }
    }

    func rows(on size: SpotSize) -> [String] {
        shown(in: Style.Variant.card(size)).filter { $0.range(of: "^row[0-9]+$", options: .regularExpression) != nil }
    }
}
