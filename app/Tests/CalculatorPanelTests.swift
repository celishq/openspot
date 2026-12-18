import XCTest
@testable import OpenspotCore

@MainActor
final class CalculatorPanelTests: PanelCase {
    private var frameWait: DispatchTimeInterval = .milliseconds(2)
    private let rates = #"{"date":"2026-11-10","usd":{"usd":1,"eur":0.8973,"uah":45.4772}}"#

    override func runs(files: AppPlaces) -> SpotRuns {
        SpotRuns(environment: TestEnvironment.values, stopPause: 0.2, frameWait: frameWait, cache: SpotCache(folder: folder.appendingPathComponent("cache")))
    }

    private func openPanel() async throws {
        let source = Repo.spot("calculator")
        try FileManager.default.copyItem(at: source, to: spots.appendingPathComponent(source.lastPathComponent))
        listen(CommandAPI(mac: Mac(), places: model.files, runs: model.runs))
        await model.reload()
        model.isShown = true
        model.panelWillShow()
    }

    func testAKeyShowsTheRowOfASumInItsOwnTurn() async throws {
        frameWait = .seconds(10)
        relaunch()
        try await openPanel()
        model.search("2+2")
        try await wait("the loaded calculator") { model.visible.first?.id == "calculator\n4" }
        model.search("")

        model.search("12*(3+4)")

        XCTAssertEqual(model.visible.first?.id, "calculator\n84")
    }

    func testACurrencyWithKeptRatesShowsItsAnswerInItsOwnTurn() async throws {
        frameWait = .seconds(10)
        relaunch()
        try model.runs.cache.keep(rates, as: "rates", of: "calculator")
        try await openPanel()
        model.search("2+2")
        try await wait("the loaded calculator") { model.visible.first?.id == "calculator\n4" }
        model.search("")

        model.search("15 usd in eur")

        XCTAssertEqual(model.visible.first?.id, "calculator\n13.46")
    }

        func testACurrencyShowsTheLoadingRowUntilItsRatesComeThenItsAnswer() async throws {
        let source = "https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/usd.json"
        FakeWeb.answers.withLock { $0[source] = .init(status: 200, body: Data(rates.utf8), headers: [:]) }
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30)
        try await openPanel()

        model.search("15 usd in eur")

        try await wait("the answer from the fetched rates") { model.visible.first?.id == "calculator\n13.46" }
        XCTAssertEqual(FakeWeb.asked.withLock { $0.filter { $0.url?.absoluteString == source }.count }, 1)
    }
}
