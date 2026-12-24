import XCTest
@testable import OpenspotCore

final class DateReadTests: XCTestCase {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let now = Date(timeIntervalSince1970: 1_794_402_300)

    private func read(_ words: String, languages: [String] = ["en"], region: String = "en_US") -> String {
        block(words, languages: languages, region: region).split(separator: "\n").filter { !$0.hasPrefix("at=") && !$0.hasPrefix("seconds=") }.map { "\($0)\n" }.joined()
    }

    private func block(_ words: String, at moment: Date? = nil, choices: TimeChoices = TimeChoices(), languages: [String] = ["en"], region: String = "en_US") -> String {
        DateCall.block(of: words, now: moment ?? now, zone: berlin, choices: choices, languages: languages, locale: Locale(identifier: region))
    }

    private func at(_ words: String, at moment: Date? = nil, choices: TimeChoices = TimeChoices()) -> String {
        block(words, at: moment, choices: choices).split(separator: "\n").first { $0.hasPrefix("at=") }.map { String($0.dropFirst(3)) } ?? ""
    }

    private func berlinTime(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = berlin
        return calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    func testWordsThatNameADayPrintItsDayWithNoTime() {
        XCTAssertEqual(read("25 dec"), "item=2026-12-25\ntime=false\n")
        XCTAssertEqual(read("next friday"), "item=2026-11-20\ntime=false\n")
        XCTAssertEqual(read("in 3 weeks"), "item=2026-12-02\ntime=false\n")
    }

    func testWordsThatNameATimePrintItInTheZoneOfTheClock() {
        XCTAssertEqual(read("tomorrow 3pm"), "item=2026-11-12 15:00\ntime=true\n")
        XCTAssertEqual(DateCall.block(of: "tomorrow 3pm", now: now, zone: TimeZone(identifier: "Asia/Tokyo")!, languages: ["en"], locale: Locale(identifier: "en_US")).split(separator: "\n").prefix(2).map { "\($0)\n" }.joined(), "item=2026-11-12 15:00\ntime=true\n")
        XCTAssertEqual(read(" dec 25 2026 3pm "), "item=2026-12-25 15:00\ntime=true\n")
    }

    func testWordsThatAreMoreThanADatePrintNothing() {
        for words in ["tomorrow never dies", "call mom tomorrow", "today show", "safari", "", "45", "303030", "5 apples", "christmas party"] {
            XCTAssertEqual(read(words), "", words)
        }
    }

    func testTheCommandTakesTheWordsOfTheDate() {
        XCTAssertEqual(CommandLineCall(arguments: ["date", "read", "25", "dec"], spot: "own")?.value as? DateCall, .read("25 dec", TimeChoices()))
        XCTAssertEqual(
            CommandLineCall(arguments: ["date", "read", "--morning", "9:30", "--evening", "18:00", "--later", "2", "--weekend", "sunday", "tomorrow"], spot: "own")?.value as? DateCall,
            .read("tomorrow", TimeChoices(morning: 570, evening: 1080, later: 2, weekend: 1))
        )
        XCTAssertNil(CommandLineCall(arguments: ["date", "read", "--morning", "noon", "tomorrow"], spot: "own")?.value as? DateCall)
        XCTAssertEqual(CommandLineCall(arguments: ["date", "read"], spot: "own")?.value as? DateCall, .read(nil, TimeChoices()))
    }

    func testALengthFromNowNamesATimeAndALengthOfDaysNamesADay() {
        XCTAssertEqual(read("2h"), "item=2026-11-11 16:05\ntime=true\n")
        XCTAssertEqual(read("30m"), "item=2026-11-11 14:35\ntime=true\n")
        XCTAssertEqual(read("1h30"), "item=2026-11-11 15:35\ntime=true\n")
        XCTAssertEqual(read("1h 30m"), "item=2026-11-11 15:35\ntime=true\n")
        XCTAssertEqual(read("45 min"), "item=2026-11-11 14:50\ntime=true\n")
        XCTAssertEqual(read("in 2 hours"), "item=2026-11-11 16:05\ntime=true\n")
        XCTAssertEqual(read("2d"), "item=2026-11-13\ntime=false\n")
        XCTAssertEqual(read("in 1 month"), "item=2026-12-11\ntime=false\n")
    }

    func testALengthOfHoursMinutesAndSecondsSaysHowLongItIs() {
        let lengths = [
            "90s": 90, "10m5s": 605, "1h 30m 5s": 5405, "1h30": 5400, "1.5 hours": 5400, "10-minute": 600, "2 hours and 30 minutes": 9000,
            "half an hour": 1800, "half hour": 1800, "an hour and a half": 5400, "2 and a half hours": 9000, "an hour and 5 minutes": 3900,
            "quarter of an hour": 900, "three quarters of an hour": 2700, "in 25 minutes": 1500
        ]
        for (words, seconds) in lengths {
            XCTAssertEqual(block(words).split(separator: "\n").last, "seconds=\(seconds)", words)
        }
        for words in ["2d", "tomorrow 3pm", "2h ago", "a second", "10m tea", "10 m5"] {
            XCTAssertFalse(block(words).contains("seconds="), words)
        }
    }

    func testALengthWithSecondsEndsToTheSecond() {
        XCTAssertEqual(at("90s", at: now.addingTimeInterval(7)), ISO8601DateFormatter.string(from: now.addingTimeInterval(97), timeZone: berlin, formatOptions: .withInternetDateTime))
    }

    func testDigitsNameADateInTheOrderOfTheRegion() {
        XCTAssertEqual(read("122526"), "item=2026-12-25\ntime=false\n")
        XCTAssertEqual(read("251226", region: "de_DE"), "item=2026-12-25\ntime=false\n")
        XCTAssertEqual(read("25122026", region: "de_DE"), "item=2026-12-25\ntime=false\n")
        XCTAssertEqual(read("251226"), "")
    }

    func testNextWeekMonthAndYearNameTheirFirstDay() {
        XCTAssertEqual(read("next week"), "item=2026-11-16\ntime=false\n")
        XCTAssertEqual(read("next month"), "item=2026-12-01\ntime=false\n")
        XCTAssertEqual(read("next year"), "item=2027-01-01\ntime=false\n")
    }

    func testANamedDayIsTheNextOneToCome() {
        XCTAssertEqual(read("christmas"), "item=2026-12-25\ntime=false\n")
        XCTAssertEqual(read("next Christmas"), "item=2026-12-25\ntime=false\n")
        XCTAssertEqual(read("christmas eve"), "item=2026-12-24\ntime=false\n")
        XCTAssertEqual(read("new year"), "item=2027-01-01\ntime=false\n")
        XCTAssertEqual(read("halloween"), "item=2027-10-31\ntime=false\n")
        XCTAssertEqual(read("valentine's day"), "item=2027-02-14\ntime=false\n")
        XCTAssertEqual(read("easter"), "item=2027-03-28\ntime=false\n")
    }

    func testTheWordsOfEachLanguageOfTheMacReadAsTheirDate() {
        XCTAssertEqual(read("morgen 15:00", languages: ["de"]), "item=2026-11-12 15:00\ntime=true\n")
        XCTAssertEqual(read("Freitag", languages: ["de"]), "item=2026-11-13\ntime=false\n")
        XCTAssertEqual(read("nächste Woche", languages: ["de"]), "item=2026-11-16\ntime=false\n")
        XCTAssertEqual(read("in 2 Stunden", languages: ["de"]), "item=2026-11-11 16:05\ntime=true\n")
        XCTAssertEqual(read("Weihnachten", languages: ["de"]), "item=2026-12-25\ntime=false\n")
        XCTAssertEqual(read("demain 15:00", languages: ["fr"]), "item=2026-11-12 15:00\ntime=true\n")
        XCTAssertEqual(read("mañana", languages: ["es"]), "item=2026-11-12\ntime=false\n")
        XCTAssertEqual(read("через 3 дня", languages: ["ru"]), "item=2026-11-14\ntime=false\n")
    }

    func testAtIsTheMomentInISOAndADayWithNoTimeComesAtTheMorning() {
        XCTAssertEqual(block("tomorrow"), "item=2026-11-12\ntime=false\nat=2026-11-12T08:00:00+01:00\n")
        XCTAssertEqual(at("tomorrow", choices: TimeChoices(morning: 570)), "2026-11-12T09:30:00+01:00")
        XCTAssertEqual(at("2h"), "2026-11-11T16:05:00+01:00")
    }

    func testLaterWaitsItsHoursByDayAndIsTheMorningAtNight() {
        XCTAssertEqual(at("later"), "2026-11-11T17:05:00+01:00")
        XCTAssertEqual(at("later", choices: TimeChoices(later: 2)), "2026-11-11T16:05:00+01:00")
        XCTAssertEqual(at("later", at: berlinTime(11, 22, 5)), "2026-11-12T08:00:00+01:00")
        XCTAssertEqual(at("later", at: berlinTime(11, 1, 5)), "2026-11-11T08:00:00+01:00")
    }

    func testEveningAndTonightAreThisEveningOrTomorrowsOnceItPassed() {
        XCTAssertEqual(at("evening"), "2026-11-11T19:00:00+01:00")
        XCTAssertEqual(at("tonight"), "2026-11-11T19:00:00+01:00")
        XCTAssertEqual(at("this evening", at: berlinTime(11, 22, 5)), "2026-11-12T19:00:00+01:00")
    }

    func testTheWeekendIsItsNextFirstDayAndOnAWeekendTheOneAfter() {
        XCTAssertEqual(at("weekend"), "2026-11-14T08:00:00+01:00")
        XCTAssertEqual(at("the weekend", choices: TimeChoices(weekend: 1)), "2026-11-15T08:00:00+01:00")
        XCTAssertEqual(at("weekend", at: berlinTime(14, 10)), "2026-11-21T08:00:00+01:00")
        XCTAssertEqual(at("weekend", at: berlinTime(15, 10)), "2026-11-21T08:00:00+01:00")
    }

    func testAnHourAMonthAndNextWeekAsTheTilesNameThem() {
        XCTAssertEqual(at("in an hour"), "2026-11-11T15:05:00+01:00")
        XCTAssertEqual(at("in a month"), "2026-12-11T08:00:00+01:00")
        XCTAssertEqual(at("next week"), "2026-11-16T08:00:00+01:00")
        XCTAssertEqual(at("next week", at: berlinTime(16, 9)), "2026-11-23T08:00:00+01:00")
    }

    func testALengthAgoAndLastWeekMonthAndYearNameADayGoneBy() {
        XCTAssertEqual(read("3 days ago"), "item=2026-11-08\ntime=false\n")
        XCTAssertEqual(read("2 hours ago"), "item=2026-11-11 12:05\ntime=true\n")
        XCTAssertEqual(read("last week"), "item=2026-11-02\ntime=false\n")
        XCTAssertEqual(read("last month"), "item=2026-10-01\ntime=false\n")
        XCTAssertEqual(read("last year"), "item=2025-01-01\ntime=false\n")
    }

    func testWithNoWordsEachLineOfStdinGetsABlockOfItsOwn() {
        let text = DateCall.blocks(of: "tomorrow\nbuy milk\n2h\n", now: now, zone: berlin, languages: ["en"], locale: Locale(identifier: "en_US"))

        XCTAssertEqual(text, "words=tomorrow\nitem=2026-11-12\ntime=false\nat=2026-11-12T08:00:00+01:00\n\nwords=buy milk\n\nwords=2h\nitem=2026-11-11 16:05\ntime=true\nat=2026-11-11T16:05:00+01:00\nseconds=7200\n")
    }

    func testSecondsAtTheEndOfATitleAreNoTime() {
        for title in ["Listen to 80s", "Buy size 5 s", "Play the 60s", "Wait 90 seconds"] {
            XCTAssertNil(TimeWords(title, languages: ["en"], locale: Locale(identifier: "en_US")).found(now: now, zone: berlin), title)
        }
        XCTAssertEqual(TimeWords("Call mom in 2h", languages: ["en"], locale: Locale(identifier: "en_US")).found(now: now, zone: berlin)?.rest, "Call mom")
    }
}
