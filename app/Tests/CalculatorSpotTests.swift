import XCTest
@testable import OpenspotCore

final class CalculatorSpotTests: RepoSpotsCase {
    private var calculator: Spot {
        get throws { try XCTUnwrap(try scan.spots.first { $0.name == "Calculator" }) }
    }

    func testTheSearchAnswersSumsUnitsCurrenciesAndDatesAndLeavesNames() async throws {
        let sums = [
            "2*(3+4)", "15% of 80", "-5+2", "(1+2)*3", ".5*2", "$15", "€20 in usd", "5 km in mi", "15 usd in eur",
            "now in tokyo", "3pm tokyo in kyiv", "sqrt 2", "pi*2", "time in london", "₹500 in usd", "the time in tokyo",
        ]
        let names = ["safari", "notes", "calculator", "timer", "nowhere", "instagram", "pinterest", "logic pro", "nextcloud", "daystar", "lastpass"]

        try await withPrivateHome { _ in
            var unanswered: [String] = []
            for sum in sums where try await self.calculator.search(sum, timeout: 60).answers.isEmpty { unanswered.append(sum) }
            var answered: [String] = []
            for name in names where try await !self.calculator.search(name, timeout: 60).answers.isEmpty { answered.append(name) }
            XCTAssertEqual(unanswered, [])
            XCTAssertEqual(answered, [])
        }
    }

    func testTheCalculatorOnlyAnswersAndHasNoCard() throws {
        let calculator = try calculator

        XCTAssertFalse(calculator.triggers.shows)
        XCTAssertFalse(calculator.isOnPanel)
        XCTAssertFalse(calculator.isFound)
        XCTAssertFalse(calculator.places.contains(.panel))
    }

    private let rates = #"{"date":"2026-11-10","usd":{"usd":1,"eur":0.8973,"uah":45.4772}}"#

    func testAnAnswerIsALargeCardOfTheSumOverTheAnswerThatFillsIt() async throws {
        try await withPrivateHome { _ in
            let answers = try await self.calculator.search("1000+234", timeout: 60).answers

            XCTAssertEqual(answers.map(\.run), ["1234"])
            XCTAssertEqual(answers.first?.card?.face.answerSize, .large)
            XCTAssertEqual(answers.first?.card?.face.parts.map(\.id), ["answer", "sum"])
            XCTAssertEqual(answers.first?.card?.face.parts.map(\.title), [nil, "1000 + 234"])
            XCTAssertEqual(answers.first?.card?.face.node("answer")?.style.grows, true)
            XCTAssertEqual(answers.first?.openTitle, "Copy")
        }
    }

    private func keep(_ value: String, as name: String, in home: URL) throws {
        let spot = try calculator
        try SpotCache.standard(environment: ["HOME": home.path]).keep(value, as: name, of: spot.dataName ?? spot.id)
    }

    func testACurrencyReadsTheKeptRatesAndShowsItsSymbolFaint() async throws {
        try await withPrivateHome { home in
            try self.keep(self.rates, as: "rates", in: home)

            let answers = try await self.calculator.search("15 usd in eur", timeout: 60).answers

            XCTAssertEqual(answers.map(\.run), ["13.46"])
            XCTAssertEqual(answers.first?.card?.face.parts.last?.title.map { $0.hasPrefix("15 USD in EUR · rates of") }, true)
            XCTAssertEqual(answers.first?.card?.face.parts.first?.numberPieces.contains(where: \.isUnit), true)
        }
    }

    func testATimeInAnotherZoneKeepsTheZoneItWasReadIn() async throws {
        try await withPrivateHome { _ in
            let answers = try await self.calculator.search("3pm tokyo in berlin", timeout: 60).answers

            XCTAssertEqual(answers.first?.card?.face.parts.last?.title.map { $0.hasSuffix("· Tokyo") }, true)
        }
    }

    func testNoKeptRatesShowARowThatTheyAreComing() async throws {
        try await withPrivateHome { _ in
            let rows = try await self.calculator.search("15 usd in eur", timeout: 60).items

            XCTAssertEqual(rows.map(\.title), ["Getting exchange rates"])
        }
    }

    func testAFailureOfTheRatesShowsARowThatSaysHowToGetThem() async throws {
        try await withPrivateHome { home in
            try self.keep("offline", as: "rates-failure", in: home)

            let rows = try await self.calculator.search("15 usd in eur", timeout: 60).items

            XCTAssertEqual(rows.map(\.title), ["No exchange rates"])
            XCTAssertEqual(rows.first?.subtitle, "Openspot cannot get exchange rates. Connect to the internet, then type again.")
        }
    }

    func testADeadSourceShowsARowThatSaysWhatStillWorks() async throws {
        try await withPrivateHome { home in
            try self.keep("unavailable", as: "rates-failure", in: home)

            let rows = try await self.calculator.search("15 usd in eur", timeout: 60).items

            XCTAssertEqual(rows.map(\.title), ["No exchange rates"])
            XCTAssertEqual(rows.first?.subtitle, "The source of the rates does not answer. Sums, units and dates still work. Try again later.")
        }
    }

    func testAPickCopiesThePlainValue() async throws {
        try await withPrivateHome { home in
            try await self.calculator.perform("press", input: "input.openspot.item=13.46\n", timeout: 60)

            XCTAssertEqual(self.toasts(in: home), ["Copied 13.46"])
            XCTAssertEqual(try String(contentsOf: home.appendingPathComponent("clipboard"), encoding: .utf8), "13.46")
        }
    }

    func testTheCalculatorRunsInline() throws {
        XCTAssertEqual(try calculator.mode, .inline)
    }
}

@MainActor
private extension Spot {
    func search(_ text: String, timeout: TimeInterval) async throws -> Frame {
        try await answer("search", input: "input.openspot.query=\(text)\n", timeout: timeout)
    }
}
