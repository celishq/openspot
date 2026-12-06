import XCTest
@testable import OpenspotCore

final class RemindersTests: XCTestCase {
    private let family = CalendarList(id: "7D10", title: "Family", account: "iCloud", color: "#FF9500")

    private var clock: Calendar {
        var clock = Calendar(identifier: .gregorian)
        clock.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return clock
    }

    private func at(_ hour: Int, _ minute: Int = 0, day: Int = 10) -> Date {
        clock.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func reminder(_ id: String, _ title: String, due: Date?, allDay: Bool = false, doneAt: Date? = nil) -> Reminder {
        Reminder(id: id, title: title, due: due, isAllDay: allDay, list: family, doneAt: doneAt)
    }

    private func reminders(_ store: FakeReminderStore, isInShow: Bool = true) -> Reminders {
        Reminders(store: store, now: at(9, 40), clock: clock, locale: Locale(identifier: "en_GB"), isInShow: isInShow)
    }

    private func rows(_ text: String) -> [TextBlock] {
        TextBlock.blocks(in: text)
    }

    func testDueHoldsLateAndTodaysRemindersAndThoseDoneTodayInTheOrderOfTheirDueTime() async throws {
        let store = FakeReminderStore(reminders: [
            reminder("evening", "Water the plants", due: at(18)),
            reminder("tomorrow", "Pay rent", due: at(9, day: 11)),
            reminder("late", "Call mom", due: at(18, day: 9)),
            reminder("ticked", "Take pills", due: at(8), doneAt: at(8, 5)),
            reminder("day", "Buy stamps", due: at(0), allDay: true),
            reminder("someday", "Read a book", due: nil)
        ])

        let rows = rows(try await reminders(store).due(days: 1, hiding: []))

        XCTAssertEqual(rows.map { $0.value("title") }, ["Call mom", "Buy stamps", "Take pills", "Water the plants"])
        XCTAssertEqual(rows.map { $0.value("detail") }, ["Late · Yesterday 18:00 · Family", "Today · Family", "Done · Family", "18:00 · Family"])
        XCTAssertEqual(rows.map { $0.value("tone") }, ["bad", nil, nil, nil])
        XCTAssertEqual(rows.map { $0.value("done") }, ["false", "false", "true", "false"])
        XCTAssertEqual(rows.map { $0.value("icon") }, ["circle", "circle", "checkmark.circle.fill", "circle"])
        XCTAssertEqual(rows[0].value("item"), "reminder:late")
        XCTAssertEqual(rows[0].value("due"), "2026-11-09T18:00:00+01:00")
        XCTAssertEqual(rows[1].value("allday"), "true")
        XCTAssertEqual(rows[0].value("list"), "7D10")
        XCTAssertEqual(rows[0].value("color"), "#FF9500")
        XCTAssertEqual(store.ranges.last, FakeReminderStore.Range(start: at(0), end: at(0, day: 11), hidden: []))
    }

    func testTwoDaysAddTomorrowAndAReminderDoneTodayForALaterDayStaysOut() async throws {
        let store = FakeReminderStore(reminders: [
            reminder("tomorrow", "Pay rent", due: at(9, day: 11)),
            reminder("later", "Renew passport", due: at(9, day: 13), doneAt: at(9))
        ])

        let rows = rows(try await reminders(store).due(days: 2, hiding: ["7D10"]))

        XCTAssertEqual(rows.map { $0.value("detail") }, ["Tomorrow 09:00 · Family"])
        XCTAssertEqual(store.ranges.last?.hidden, ["7D10"])
    }

    func testALateReminderOfAWholeDaySaysItsDay() async throws {
        let store = FakeReminderStore(reminders: [reminder("late", "Buy stamps", due: at(0, day: 9), allDay: true)])

        let text = try await reminders(store).due(days: 1, hiding: [])
        let row = try XCTUnwrap(rows(text).first)

        XCTAssertEqual(row.value("detail"), "Late · Yesterday · Family")
        XCTAssertEqual(row.value("tone"), "bad")
    }

    func testDoneTicksAndOpensAgainTheReminderWhoseIdTheListPrinted() async throws {
        let store = FakeReminderStore(reminders: [reminder("late", "Call mom", due: at(18, day: 9))])
        let text = try await reminders(store).due(days: 1, hiding: [])
        let id = try XCTUnwrap(rows(text).first?.value("item"))

        let ticked = try await reminders(store, isInShow: false).done(id, true)
        let opened = try await reminders(store, isInShow: false).done(id, false)

        XCTAssertEqual(ticked, "")
        XCTAssertEqual(opened, "")
        XCTAssertEqual(store.marks, [.init(id: "late", isDone: true), .init(id: "late", isDone: false)])
    }

    func testDoneOfAnIdThatNamesNoReminderFails() async throws {
        let store = FakeReminderStore(reminders: [reminder("late", "Call mom", due: at(18, day: 9))])

        for id in ["reminder:gone", "event:late/1700000000", "late"] {
            do {
                _ = try await reminders(store, isInShow: false).done(id, true)
                XCTFail("\(id) was ticked")
            } catch SpotError.failed(1, let message, _) {
                XCTAssertEqual(message, "Openspot cannot find \(id). Read the list again, and use the id of one of its rows.")
            }
        }
        XCTAssertEqual(store.marks, [])
    }

    func testMoveSetsTheDueTimeThatTheWordsReadFromNow() async throws {
        let store = FakeReminderStore(reminders: [reminder("late", "Call mom", due: at(18, day: 9))])

        let text = try await reminders(store, isInShow: false).move("reminder:late", to: "in 1 hour", isDry: false)
        let row = try XCTUnwrap(rows(text).first)

        XCTAssertEqual(store.moves, [.init(id: "late", due: at(10, 40), isAllDay: false)])
        XCTAssertEqual(row.value("item"), "reminder:late")
        XCTAssertEqual(row.value("detail"), "10:40 · Family")
        XCTAssertNil(row.value("tone"))
    }

    func testMoveToADayWithNoTimeMakesAReminderOfTheWholeDay() async throws {
        let store = FakeReminderStore(reminders: [reminder("late", "Call mom", due: at(18, day: 9))])

        let text = try await reminders(store, isInShow: false).move("reminder:late", to: "tomorrow", isDry: false)
        let row = try XCTUnwrap(rows(text).first)

        XCTAssertEqual(store.moves, [.init(id: "late", due: at(0, day: 11), isAllDay: true)])
        XCTAssertEqual(row.value("detail"), "Tomorrow · Family")
    }

    func testADryMovePrintsTheMovedRowAndChangesNothing() async throws {
        let store = FakeReminderStore(reminders: [reminder("late", "Call mom", due: at(18, day: 9))])

        let text = try await reminders(store).move("reminder:late", to: "tomorrow 9:00", isDry: true)
        let row = try XCTUnwrap(rows(text).first)

        XCTAssertEqual(row.value("detail"), "Tomorrow 09:00 · Family")
        XCTAssertEqual(store.moves, [])
    }

    func testMoveReadsEachTimeThatAgendaOffers() async throws {
        let store = FakeReminderStore(reminders: [reminder("late", "Call mom", due: at(18, day: 9))])
        var details: [String?] = []

        for words in ["in an hour", "evening", "tomorrow", "weekend", "next week"] {
            let text = try await reminders(store).move("reminder:late", to: words, isDry: true)
            details.append(rows(text).first?.value("detail"))
        }

        XCTAssertEqual(details, ["10:40 · Family", "19:00 · Family", "Tomorrow · Family", "Sat 14 Nov · Family", "Mon 16 Nov · Family"])
    }

    func testMoveFailsOnWordsWithNoTimeAndOnAnIdOfNoReminder() async throws {
        let store = FakeReminderStore(reminders: [reminder("late", "Call mom", due: at(18, day: 9))])

        for (id, words, said) in [
            ("reminder:late", "banana", "Openspot found no time in `banana`. Write one such as `in 1 hour` or `tomorrow 9:00`."),
            ("reminder:gone", "tomorrow", "Openspot cannot find reminder:gone. Read the list again, and use the id of one of its rows.")
        ] {
            do {
                _ = try await reminders(store, isInShow: false).move(id, to: words, isDry: false)
                XCTFail("\(id) moved")
            } catch SpotError.failed(1, let message, _) {
                XCTAssertEqual(message, said)
            }
        }
        XCTAssertEqual(store.moves, [])
    }

    func testRemindersAskForTheirOwnLeaveAndARefusalLinksToItsPane() async throws {
        let unasked = FakeReminderStore(reminders: [], access: .unasked)
        let read = try await reminders(unasked).due(days: 1, hiding: [])
        XCTAssertEqual(read, "status=unasked\n")
        XCTAssertEqual(unasked.asks, 0)

        let refused = FakeReminderStore(reminders: [], access: .unasked, answer: .denied)
        do {
            _ = try await reminders(refused, isInShow: false).due(days: 1, hiding: [])
            XCTFail("a refusal printed a list")
        } catch SpotError.failed(1, let message, fix: let link?) {
            XCTAssertEqual(refused.asks, 1)
            XCTAssertEqual(message, "Openspot has no permission to use your reminders. Allow Openspot in Privacy & Security › Reminders, then try again.")
            XCTAssertEqual(link.absoluteString, "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders")
        }
    }

    func testTheListsAreRows() async throws {
        let store = FakeReminderStore(lists: [family])

        let rows = rows(try await reminders(store).lists())

        XCTAssertEqual(rows.map { $0.value("item") }, ["7D10"])
        XCTAssertEqual(rows.first?.value("detail"), "iCloud")
    }
}
