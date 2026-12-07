import XCTest
@testable import OpenspotCore

@MainActor
final class AttachmentLifetimeTests: AttachmentCase {
    private let clock = FakeClock()

    override func setUp() async throws {
        try await super.setUp()
        let files = model.files
        model.quit()
        model = SpotsModel(host: host, files: files, runs: SpotRuns(clock: clock.value, stopPause: stopPause))
        host.model = model
        takeCalls()
        host.frontApp = FrontApp(bundleID: "com.apple.Safari")
    }

    private func sourceOnce(adds words: String) throws {
        let mark = path("added")
        try script("tab", toml: "title = 'tab'\nuses = { attachment = '' }\n\n[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show)
            [ -f '\(mark)' ] || { touch '\(mark)'; \(cli) attachment add \(words) 2>> '\(self.path("errors"))'; }
            echo 0 >> '\(path("done"))' ;;
        esac
        """)
    }

    private var isIdle: Bool {
        model.runsByID.values.allSatisfy(\.calls.isEmpty)
    }

    private func hide() {
        model.isShown = false
        model.panelDidHide()
    }

    func testAChipAddedForATimeStaysAcrossAReopenAndGoesAtItsEndWhileThePanelShows() async throws {
        try taker(takes: "'url'")
        try sourceOnce(adds: "--for 60 url=https://example.com/a")
        await open()
        try await wait("the chip") { self.chips.count == 1 }
        try await wait("the end of the first show") { self.log("done").count == 1 && self.isIdle }
        hide()
        clock.advance(by: 20)

        await model.reload()
        model.panelWillShow()
        try await wait("the second open") { self.log("done").count == 2 && self.model.isShown && self.isIdle }

        XCTAssertEqual(chips.map(\.value?.payload), [.url("https://example.com/a")])
        try await wait("the watch of the chip's end") { self.clock.isSleeping(for: 40) }
        clock.advance(by: 30)
        XCTAssertEqual(chips.count, 1)
        clock.advance(by: 15)
        try await wait("the end of the chip's time") { self.chips.isEmpty }
    }

    func testChipsAddedForATimeKeepTheNewestFirstAcrossAReopen() async throws {
        try taker(takes: "'url'")
        try sourceOnce(adds: "--for 60 url=https://example.com/a; \(cli) attachment add --for 60 url=https://example.com/b")
        await open()
        try await wait("both chips") { self.chips.count == 2 }
        try await wait("the end of the first show") { self.log("done").count == 1 && self.isIdle }
        hide()

        await model.reload()
        model.panelWillShow()
        try await wait("the second open") { self.log("done").count == 2 && self.model.isShown && self.isIdle }

        XCTAssertEqual(chips.map(\.value?.payload), [.url("https://example.com/b"), .url("https://example.com/a")])
    }

    func testAChipAddedForATimeGoesAtTheOpenAfterItsEnd() async throws {
        try taker(takes: "'url'")
        try sourceOnce(adds: "--for 60 url=https://example.com/a")
        await open()
        try await wait("the chip") { self.chips.count == 1 }
        try await wait("the end of the first show") { self.log("done").count == 1 && self.isIdle }
        hide()
        clock.advance(by: 61)

        await open()
        try await wait("the second open") { self.log("done").count == 2 }

        XCTAssertEqual(chips, [])
    }

    func testAChipWithNoTimeGoesAtTheNextOpen() async throws {
        try taker(takes: "'url'")
        try sourceOnce(adds: "url=https://example.com/a")
        await open()
        try await wait("the chip") { self.chips.count == 1 }
        try await wait("the end of the first show") { self.log("done").count == 1 && self.isIdle }
        hide()
        clock.advance(by: 1)

        await open()
        try await wait("the second open") { self.log("done").count == 2 }

        XCTAssertEqual(chips, [])
    }

    func testATimeThatIsNotADurationFailsWithExit2() async throws {
        try taker(takes: "'url'")
        try sourceOnce(adds: "--for soon url=https://example.com/a")

        await open()

        try await wait("the add") { self.log("done").count == 1 }
        XCTAssertEqual(log("errors"), ["`openspot attachment add --for` takes a time, such as 90 or 2m."])
        XCTAssertEqual(chips, [])
    }

    func testAKeptChipOfAPickSourceTakesThePlaceOfItsUnreadChipAtTheNextOpen() {
        var stack = AttachmentStack()
        let start = Date(timeIntervalSince1970: 1000)
        stack.open(over: nil, sources: [("tab", .symbol("globe"), true)], at: start)
        stack.fill("tab#a", with: Thing(url: "https://example.com/a"), look: nil, until: start.addingTimeInterval(60))

        stack.open(over: nil, sources: [("tab", .symbol("globe"), true)], at: start.addingTimeInterval(20))

        XCTAssertEqual(stack.chips.map(\.source), ["tab#a"])
    }
}
