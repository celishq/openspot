import XCTest
@testable import OpenspotCore

final class DateReadTests: XCTestCase {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!
    private let now = Date(timeIntervalSince1970: 1_794_402_300)

    private func read(_ words: String, languages: [String] = ["en"], region: String = "en_US") -> String {
        DateCall.block(of: words, now: now, zone: berlin, languages: languages, locale: Locale(identifier: region))
    }

    func testWordsThatNameADayPrintItsDayWithNoTime() {
        XCTAssertEqual(read("25 dec"), "item=2026-12-25\ntime=false\n")
        XCTAssertEqual(read("next friday"), "item=2026-11-20\ntime=false\n")
        XCTAssertEqual(read("in 3 weeks"), "item=2026-12-02\ntime=false\n")
    }

    func testWordsThatNameATimePrintItInTheZoneOfTheClock() {
        XCTAssertEqual(read("tomorrow 3pm"), "item=2026-11-12 15:00\ntime=true\n")
        XCTAssertEqual(DateCall.block(of: "tomorrow 3pm", now: now, zone: TimeZone(identifier: "Asia/Tokyo")!, languages: ["en"], locale: Locale(identifier: "en_US")), "item=2026-11-12 15:00\ntime=true\n")
        XCTAssertEqual(read(" dec 25 2026 3pm "), "item=2026-12-25 15:00\ntime=true\n")
    }

    func testWordsThatAreMoreThanADatePrintNothing() {
        for words in ["tomorrow never dies", "call mom tomorrow", "today show", "safari", "", "45", "303030", "5 apples", "christmas party"] {
            XCTAssertEqual(read(words), "", words)
        }
    }

    func testTheCommandTakesTheWordsOfTheDate() {
        XCTAssertEqual(CommandLineCall(arguments: ["date", "read", "25", "dec"], spot: "own")?.value as? DateCall, .read("25 dec"))
        XCTAssertNil(CommandLineCall(arguments: ["date", "read"], spot: "own")?.value as? DateCall)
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
}
