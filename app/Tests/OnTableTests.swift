import XCTest
@testable import OpenspotCore

final class OnTableTests: XCTestCase {
    private func refusal(_ toml: String, file: StaticString = #filePath, line: UInt = #line) throws -> String {
        let loaded = try self.loaded(toml: toml)
        XCTAssertNil(loaded.spot, file: file, line: line)
        return loaded.refused.joined(separator: "\n")
    }

    func testTheTriggersOfOnAreReadIntoTheSpot() throws {
        let loaded = try self.loaded(toml: """
        [on]
        command = ["snooze", "later"]
        search = true
        schedule = ["0 9 * * 1-5", "*/15 * * * *"]
        every = 60
        "picker.picked" = true

        [bindings]
        picker = { spot = "time-picker" }
        """)

        let spot = try XCTUnwrap(loaded.spot, loaded.refused.joined())
        let triggers = spot.triggers
        XCTAssertEqual(triggers.commands, ["snooze", "later"])
        XCTAssertTrue(spot.triggers.search)
        XCTAssertEqual(triggers.schedule.map(\.text), ["0 9 * * 1-5", "*/15 * * * *"])
        XCTAssertEqual(spot.triggers.every, 60)
        XCTAssertEqual(triggers.bindings.map(\.key), ["picker.picked"])
    }

    func testEachEventOfTheEventsTableIsAKeyOfItsOwn() throws {
        for event in SpotEvent.all.map(\.name) {
            let loaded = try self.loaded(toml: "uses = { power = 'Holds the sleep.' }\n[on]\n\"\(event)\" = true")

            let spot = try XCTUnwrap(loaded.spot, "\(event): \(loaded.refused.joined())")
            XCTAssertEqual(spot.triggers.events + spot.triggers.aloneEvents, [event])
        }
    }

    func testAnEventThatRunsAloneIsKeptApartFromTheEventsThatShow() throws {
        let spot = try XCTUnwrap(try loaded(toml: "[on]\n\"openspot.panel.open\" = true\n\"openspot.display.wake\" = \"^Studio\"").spot)

        XCTAssertEqual(spot.triggers.events, [EventName.panelOpen])
        XCTAssertEqual(spot.triggers.aloneEvents, [EventName.displayWake])
        XCTAssertTrue(spot.triggers.runs(EventName.displayWake, value: "Studio Display"))
        XCTAssertFalse(spot.triggers.runs(EventName.displayWake, value: "Built-in Retina Display"))
        XCTAssertFalse(spot.triggers.admits(EventName.displayWake, value: "Studio Display"))
    }

    func testACalendarOrAReminderChangeTakesNoValue() throws {
        for event in ["openspot.calendar.change", "openspot.reminders.change"] {
            XCTAssertEqual(try loaded(toml: "[on]\n\"\(event)\" = true").spot?.triggers.events, [event], event)
            XCTAssertNil(try loaded(toml: "[on]\n\"\(event)\" = \"^a$\"").spot, event)
        }
    }

    func testAnEventWithAValueTakesARegularExpressionOfIt() throws {
        let spot = try XCTUnwrap(try loaded(toml: "[on]\n\"openspot.power.change\" = \"^ac$\"").spot)

        XCTAssertEqual(spot.triggers.admits(EventName.powerChange, value: "ac"), true)
        XCTAssertEqual(spot.triggers.admits(EventName.powerChange, value: "battery"), false)
        for event in ["openspot.disk.mount", "openspot.device.connect"] {
            let other = try XCTUnwrap(try loaded(toml: "[on]\n\"\(event)\" = \"^a$\"").spot, event)
            XCTAssertEqual(other.triggers.admits(event, value: "a"), true, event)
            XCTAssertEqual(other.triggers.admits(event, value: "b"), false, event)
        }
    }

    func testACalendarOrRemindersChangeTakesTheDaysAheadItReaches() throws {
        let calendar = try XCTUnwrap(try loaded(toml: "[on]\n\"openspot.calendar.change\" = { days = 30 }").spot)
        let reminders = try XCTUnwrap(try loaded(toml: "[on]\n\"openspot.reminders.change\" = { days = 7 }").spot)
        let plain = try XCTUnwrap(try loaded(toml: "[on]\n\"openspot.calendar.change\" = true").spot)

        XCTAssertEqual(calendar.triggers.events, [EventName.calendarChange])
        XCTAssertEqual(calendar.triggers.days, [EventName.calendarChange: 30])
        XCTAssertEqual(reminders.triggers.days, [EventName.remindersChange: 7])
        XCTAssertEqual(plain.triggers.days, [:])
        for wrong in ["30", "{ days = 0 }", "{ days = \"30\" }", "{ weeks = 2 }", "{ days = 3, hide = 1 }"] {
            XCTAssertTrue(try refusal("[on]\n\"openspot.calendar.change\" = \(wrong)").contains("\"openspot.calendar.change\" = { days = 30 }"), wrong)
        }
        XCTAssertTrue(try refusal("[on]\n\"openspot.power.change\" = { days = 3 }").contains("openspot.power.change"))
    }

    func testAnEventTakesHiddenFalseBesideItsOtherKeysAndASleepEventRefusesIt() throws {
        let on = try XCTUnwrap(try loaded(toml: "[on]\n\"openspot.power.change\" = { value = \"^battery$\", hidden = false }\n\"openspot.calendar.change\" = { days = 3, hidden = true }").spot).triggers

        XCTAssertFalse(on.reachesHidden(EventName.powerChange))
        XCTAssertTrue(on.reachesHidden(EventName.calendarChange))
        XCTAssertTrue(on.admits(EventName.powerChange, value: "battery"))
        XCTAssertFalse(on.admits(EventName.powerChange, value: "ac"))
        XCTAssertFalse(on.showing.reachesHidden(EventName.powerChange))
        XCTAssertTrue(try refusal("[on]\n\"openspot.power.change\" = { hidden = \"no\" }").contains("\"openspot.power.change\" = { value = \"<regex>\" }"))
        XCTAssertTrue(try refusal("[on]\n\"openspot.mac.wake\" = { hidden = false }").contains("openspot.mac.wake takes true."))
    }

    func testTheTriggersOfAPlaceAndOfAShowKeepTheDaysOfAnEvent() throws {
        let on = try XCTUnwrap(try loaded(toml: "[on]\n\"openspot.calendar.change\" = { days = 30 }\nsearch = true").spot).triggers

        XCTAssertEqual(on.listing([.search]).days, [EventName.calendarChange: 30])
        XCTAssertEqual(on.listing([.search]).lists, true)
        XCTAssertEqual(on.showing.days, [EventName.calendarChange: 30])
    }

    func testEachWrongTriggerFailsTheLoadWithALineThatNamesItsKey() throws {
        let cases = [
            ("search = \"([\"", "search"),
            ("\"openspot.app.front\" = \"([\"", "openspot.app.front"),
            ("schedule = [\"61 * * * *\"]", "schedule"),
            ("schedule = [\"0 9 * *\"]", "schedule"),
            ("every = 0", "every"),
            ("command = [\"/snooze\"]", "command"),
            ("\"openspot.clipboard.change\" = \"^http\"", "openspot.clipboard.change"),
            ("\"openspot.panel.open\" = \"([\"", "openspot.panel.open"),
            ("\"openspot.sheet.open\" = \"^x\"", "openspot.sheet.open"),
            ("\"openspot.screen.wake\" = \"^x\"", "openspot.screen.wake"),
            ("every = 1.5", "every"),
            ("\"picker.picked\" = 1", "picker.picked")
        ]
        for (line, key) in cases {
            let reason = try refusal("[on]\n\(line)")

            XCTAssertTrue(reason.contains(key), "\(line): \(reason)")
        }
    }

    func testAnEventOfABindingThatTheSpotDoesNotDeclareFailsTheLoad() throws {
        let reason = try refusal("[on]\n\"picker.picked\" = true")

        XCTAssertEqual(reason, "Snooze has [on] picker.picked, which names no binding picker. Add it to [bindings], such as picker = { spot = \"<id>\" }")
    }

    func testAnEventThatAnInstalledOrACoreBoundSpotDoesNotDeclareFailsTheLoadOfItsListener() throws {
        let installed = try temporaryFolder()
        try "#!/bin/sh\n".writeScript(to: installed.appendingPathComponent("picker.spot/picker.sh"), toml: "[events.picked]\nuntil = \"date\"")
        try "#!/bin/sh\n".writeScript(to: installed.appendingPathComponent("snooze.spot/snooze.sh"), toml: "[bindings]\npicker = { spot = \"picker\" }\n[on]\n\"picker.chosen\" = true")
        try "#!/bin/sh\n".writeScript(to: installed.appendingPathComponent("later.spot/later.sh"), toml: "[bindings]\npicker = { spot = \"picker\" }\n[on]\n\"picker.picked\" = true")
        let spots = try temporaryFolder()
        let core = try temporaryFolder()
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("picker.spot/picker.sh"), toml: "[events.picked]\nuntil = \"date\"")
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("snooze.spot/snooze.sh"), toml: "[bindings]\npicker = { spot = \"picker\" }\n[on]\n\"picker.chosen\" = true")
        let reason = "Snooze has [on] picker.chosen, but picker declares no event chosen. Name one of its [events]: picked"

        let fromInstalled = try SpotsFolder(url: installed).scan()
        let fromCore = try SpotsFolder(url: spots, core: core).scan()

        XCTAssertEqual(Set(fromInstalled.spots.map(\.id)), ["picker", "later"])
        XCTAssertEqual(fromInstalled.refused.map(\.reason), [reason])
        XCTAssertEqual(fromCore.spots.map(\.id), ["picker"])
        XCTAssertEqual(fromCore.refused.map(\.reason), [reason])
    }

    func testAnEventIsDeclaredWithTypedValuesAndAWrongTypeFailsTheLoad() throws {
        let spot = try XCTUnwrap(try loaded(toml: "[events.snoozed]\nurl = \"url\"\nuntil = { type = \"date\", required = true }").spot)

        XCTAssertEqual(spot.events.map(\.name), ["snoozed"])
        XCTAssertEqual(spot.events.first?.values.map(\.name), ["url", "until"])
        XCTAssertTrue(try refusal("[events.snoozed]\nurl = \"link\"").contains("[events.snoozed] url"))
    }

    func testAnActionThatTakesTheNameOfAHandlerFailsTheLoad() throws {
        let reason = try refusal("[on]\ncommand = [\"go\"]\n\n[actions.command]\ntitle = \"Go\"")

        XCTAssertTrue(reason.contains("[actions.command]"), reason)
    }

    func testThePlaceSearchListsTheItemsOfTheSpotInThePanelSearch() throws {
        let loaded = try self.loaded(toml: "places = ['search']")

        let spot = try XCTUnwrap(loaded.spot, loaded.refused.joined())
        XCTAssertEqual(spot.places, [.search])
        XCTAssertFalse(spot.triggers.search)
    }

    func testASearchOfARegexIsAFaultThatAsksForTrue() throws {
        let loaded = try self.loaded(toml: "[on]\nsearch = \"^[0-9]\"")

        XCTAssertNil(loaded.spot)
        XCTAssertTrue(loaded.refused.joined().contains("search takes true"), loaded.refused.joined())
    }

    func testACronLineFindsItsNextTime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let friday = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-20T09:00:00Z"))
        let line = try XCTUnwrap(CronLine("0 9 * * 1-5"))

        let next = line.next(after: friday, calendar: calendar)

        XCTAssertEqual(next.map { ISO8601DateFormatter().string(from: $0) }, "2026-11-23T09:00:00Z")
    }
}
