import XCTest
@testable import OpenspotCore

final class RemindersKeepTests: XCTestCase {
    private let family = CalendarList(id: "7D10", title: "Family", account: "iCloud", color: nil)
    private let openspot = CalendarList(id: "B200", title: "Openspot", account: "iCloud", color: nil)

    private var clock: Calendar {
        var clock = Calendar(identifier: .gregorian)
        clock.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return clock
    }

    private func at(_ hour: Int, _ minute: Int = 0, day: Int = 10) -> Date {
        clock.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func reminders(_ store: FakeReminderStore, isInShow: Bool = false) -> Reminders {
        Reminders(store: store, now: at(9, 40), clock: clock, locale: Locale(identifier: "en_GB"), isInShow: isInShow)
    }

    private func rows(_ text: String) -> [TextBlock] {
        TextBlock.blocks(in: text)
    }

    func testAnAddWithASetTimeKeepsTheWordsAsTheTitleWithItsPageNotesListAndNoAlertAndItsRowHandsOnItsOwnLink() async throws {
        let store = FakeReminderStore(lists: [family, openspot], defaultList: family)
        let fields = ReminderFields(url: "https://example.com/read", notes: "line one\nline two", at: "2026-11-11T08:00:00+01:00", list: "Openspot", isAlerted: false)

        let text = try await reminders(store).add("Read tomorrow at noon", isDry: false, fields: fields)
        let row = try XCTUnwrap(rows(text).first)

        XCTAssertEqual(store.added.map(\.title), ["Read tomorrow at noon"])
        XCTAssertEqual(store.added.map(\.due), [at(8, day: 11)])
        XCTAssertEqual(store.added.map(\.url), [URL(string: "https://example.com/read")])
        XCTAssertEqual(store.added.map(\.notes), ["line one\nline two"])
        XCTAssertEqual(store.added.map(\.list.id), ["B200"])
        XCTAssertEqual(store.alerts, [false])
        XCTAssertEqual(row.value("url"), "x-apple-reminderkit://REMCDReminder/saved-1")
        XCTAssertEqual(row.value("page"), "https://example.com/read")
        XCTAssertEqual(row.value("notes"), "line one\nline two")
        XCTAssertNil(row.value("link"))
    }

    func testAnAddAtNoneHasNoDateAndAListThatIsMissingIsMadeOnce() async throws {
        let store = FakeReminderStore(lists: [family], defaultList: family)
        let fields = ReminderFields(at: "none", list: "Openspot")

        _ = try await reminders(store).add("Someday maybe", isDry: false, fields: fields)
        _ = try await reminders(store).add("Another", isDry: false, fields: fields)

        XCTAssertEqual(store.added.map(\.due), [nil, nil])
        XCTAssertEqual(store.madeLists, ["Openspot"])
        XCTAssertEqual(store.added.map(\.list.title), ["Openspot", "Openspot"])
        XCTAssertEqual(store.alerts, [true, true])
    }

    func testAnAddAtTakesATimeInWordsAndADryRunHasNoLinkToHandOn() async throws {
        let store = FakeReminderStore(defaultList: family)

        let text = try await reminders(store).add("Read", isDry: true, fields: ReminderFields(url: "https://example.com", at: "tomorrow 8:00"))
        let dry = try XCTUnwrap(rows(text).first)
        _ = try await reminders(store).add("Read", isDry: false, fields: ReminderFields(at: "tomorrow 8:00"))

        XCTAssertEqual(dry.value("item"), "reminder:new")
        XCTAssertNil(dry.value("url"))
        XCTAssertEqual(dry.value("page"), "https://example.com")
        XCTAssertEqual(store.added.map(\.due), [at(8, day: 11)])
        XCTAssertEqual(store.added.map(\.title), ["Read"])
    }

    func testAnAddAtWordsThatAreNoTimeFails() async throws {
        let store = FakeReminderStore(defaultList: family)

        do {
            _ = try await reminders(store).add("Read", isDry: false, fields: ReminderFields(at: "banana"))
            XCTFail("a reminder was added")
        } catch SpotError.failed(1, let said, _) {
            XCTAssertEqual(said, "Openspot found no time in `banana`. Write one such as `tomorrow 8:00` or `2026-11-11T08:00:00+01:00`, or `none` for no date.")
        }
        XCTAssertEqual(store.added, [])
    }

    func testInListsTheOpenRemindersOfAListByTitleOrIdWithThoseOfNoDateLast() async throws {
        let store = FakeReminderStore(reminders: [
            Reminder(id: "b", title: "Someday", due: nil, isAllDay: false, list: openspot, doneAt: nil),
            Reminder(id: "c", title: "Later", due: at(18), isAllDay: false, list: openspot, doneAt: nil, url: URL(string: "https://example.com")),
            Reminder(id: "a", title: "Soon", due: at(11), isAllDay: false, list: openspot, doneAt: nil),
            Reminder(id: "d", title: "Ticked", due: at(8), isAllDay: false, list: openspot, doneAt: at(8)),
            Reminder(id: "e", title: "Other list", due: at(8), isAllDay: false, list: family, doneAt: nil)
        ], lists: [family, openspot])

        let byTitle = rows(try await reminders(store, isInShow: true).open(in: "Openspot"))
        let byID = rows(try await reminders(store, isInShow: true).open(in: "B200"))
        let missing = try await reminders(store, isInShow: true).open(in: "Nowhere")

        XCTAssertEqual(byTitle.map { $0.value("title") }, ["Soon", "Later", "Someday"])
        XCTAssertEqual(byID.map { $0.value("item") }, ["reminder:a", "reminder:c", "reminder:b"])
        XCTAssertEqual(byTitle[1].value("page"), "https://example.com")
        XCTAssertEqual(byTitle[1].value("url"), "x-apple-reminderkit://REMCDReminder/c")
        XCTAssertEqual(missing, "")
    }

    func testTheLinkOfAReminderNamesItInEachVerb() async throws {
        let store = FakeReminderStore(reminders: [Reminder(id: "9C41", title: "Call mom", due: at(18), isAllDay: false, list: family, doneAt: nil)])
        let link = "x-apple-reminderkit://REMCDReminder/9C41"

        _ = try await reminders(store).done(link, true)
        _ = try await reminders(store).move(link, to: "in 1 hour", isDry: false)
        _ = try await reminders(store).remove(link)

        XCTAssertEqual(store.marks, [.init(id: "9C41", isDone: true)])
        XCTAssertEqual(store.moves.map(\.id), ["9C41"])
        XCTAssertEqual(store.removed, ["9C41"])
    }

    func testAMoveWithNoAlertKeepsTheReminderSilentAndAPlainMoveAlerts() async throws {
        let store = FakeReminderStore(reminders: [Reminder(id: "9C41", title: "Call mom", due: at(18), isAllDay: false, list: family, doneAt: nil)])

        _ = try await reminders(store).move("reminder:9C41", to: "in 1 hour", isDry: false, isAlerted: false)
        _ = try await reminders(store).move("reminder:9C41", to: "in 2 hours", isDry: false)

        XCTAssertEqual(store.moves.map(\.isAlerted), [false, true])
    }

    func testMoveTakesASetTimeAsWell() async throws {
        let store = FakeReminderStore(reminders: [Reminder(id: "9C41", title: "Call mom", due: at(18), isAllDay: false, list: family, doneAt: nil)])

        _ = try await reminders(store).move("reminder:9C41", to: "2026-11-11T08:00:00+01:00", isDry: false)

        XCTAssertEqual(store.moves, [.init(id: "9C41", due: at(8, day: 11), isAllDay: false)])
    }

    func testRemoveOfAnIdThatNamesNoReminderFails() async throws {
        let store = FakeReminderStore()

        do {
            _ = try await reminders(store).remove("reminder:gone")
            XCTFail("a reminder was removed")
        } catch SpotError.failed(1, let said, _) {
            XCTAssertEqual(said, "Openspot cannot find reminder:gone. Read the list again, and use the id of one of its rows.")
        }
    }
}
