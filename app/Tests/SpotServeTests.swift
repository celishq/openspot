import XCTest
@testable import OpenspotCore

@MainActor
final class SpotServeTests: SpotRunsCase {
    override func setUp() async throws {
        try await super.setUp()
        takeCalls()
    }

    private func server(first: String = "printf 'item=a\\ntitle=Zero\\n'", answer: String = "printf 'call=%s\\nitem=b\\ntitle=Served %s\\n---\\nend=%s\\n---\\n' \"$n\" \"$word\" \"$n\"", stop: String = "") -> String {
        """
        \(first)
        '\(BuiltClient.url.path)' calls 2>>'\(path("errors"))' </dev/null | {
          IFS= read -r first
          printf '%s\\n' "$first" >> '\(path("serves"))'
          printf '\\nend=0\\n---\\n'
          while IFS= read -r line; do
            printf '%s\\n' "$line" >> '\(path("blocks"))'
            case "$line" in
              call=*) n=${line#call=} ;;
              arg=*) [ -n "$word" ] || word=${line#arg=} ;;
              stop=*) s=${line#stop=}; \(stop) ;;
              '') [ -z "$n" ] || { \(answer); }; n=; word= ;;
            esac
          done
        }
        """
    }

    private func served(_ sheet: SpotRun) async throws {
        try await wait("the server") { self.log("serves") == ["serve=1.0"] && sheet.calls.isEmpty }
    }

    private func pids() -> [String] {
        log("pids").filter { !$0.isEmpty }
    }

    func testALaterWordGoesToTheServerAsACallWithItsOwnTokenAndItsWord() async throws {
        try script(toml: TestSpot.command, server())
        let sheet = try sheet()

        sheet.pressCard()
        try await served(sheet)
        sheet.pressCard()

        try await wait("the served call") { self.log("blocks").contains("arg=press") && sheet.calls.isEmpty }
        let block = log("blocks").drop { !$0.hasPrefix("call=") }.prefix { !$0.isEmpty }
        XCTAssertEqual(block.first, "call=1")
        XCTAssertEqual(block.dropFirst(2).first, "arg=press")
        let token = try XCTUnwrap(block.dropFirst().first.flatMap { $0.hasPrefix("token=") ? String($0.dropFirst(6)) : nil })
        XCTAssertFalse(token.isEmpty)
        XCTAssertFalse(log("links").contains { $0.hasSuffix(" \(token)") })
        XCTAssertEqual(pids().count, 1)
    }

    func testASecondProcessCannotServeWhileOneServes() async throws {
        try script(toml: TestSpot.command, "\(releaseWait(steps: nil))\n" + server())
        let sheet = try sheet()

        sheet.pressCard()
        sheet.pressCard()
        try await wait("two processes") { self.pids().count == 2 }
        openGate()

        try await wait("one server and one refusal") { self.log("serves").sorted() == ["", "serve=1.0"] && sheet.calls.isEmpty }
        XCTAssertTrue(log("errors").contains { $0.contains("has a server already") }, log("errors").joined(separator: "\n"))
    }

    func testCallsFailsOnceTheFirstCallHasEnded() async throws {
        try script(toml: TestSpot.command, "printf 'end=0\\n---\\n'\n'\(BuiltClient.url.path)' calls </dev/null 2>>'\(path("errors"))'\necho $? >> '\(path("codes"))'")
        let sheet = try sheet()

        sheet.pressCard()

        try await wait("the refusal") { self.log("codes") == ["2"] }
        XCTAssertTrue(log("errors").contains { $0.contains("first call") }, log("errors").joined(separator: "\n"))
    }

    func testAReadThatNobodyWantsGetsAStopAndItsLateEndChangesNothing() async throws {
        let late = "printf 'call=%s\\nitem=late\\ntitle=Late\\n---\\nend=%s\\n---\\n' \"$s\" \"$s\""
        try script(toml: TestSpot.sheet, server(answer: "[ \"$word\" = show ] || printf 'end=%s\\n---\\n' \"$n\"", stop: late))
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}
        try await served(sheet)

        sheet.show(need: .change)
        try await wait("the held read") { self.log("blocks").contains("arg=show") }
        sheet.close()

        try await wait("the stop") { self.log("blocks").contains("stop=1") && sheet.calls.isEmpty }
        XCTAssertNil(sheet.failure)
        XCTAssertEqual(pids().count, 1)
    }

    func testAnEventComesAsABlockWithNoNumberNoTokenAndNoAnswer() async throws {
        try script(toml: "[on]\n\"openspot.sheet.open\" = true\n\"openspot.screen.wake\" = true", server())
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}
        try await served(sheet)

        runs.raise(.named(EventName.screenWake, value: nil))

        try await wait("the event") { self.log("blocks").contains("event=openspot.screen.wake") }
        XCTAssertFalse(log("blocks").contains { $0.hasPrefix("call=") || $0.hasPrefix("token=") })
        XCTAssertTrue(sheet.calls.isEmpty)
        XCTAssertEqual(pids().count, 1)
    }

    func testAServerHearsAwayOnceNothingShowsItsSpot() async throws {
        try script(toml: TestSpot.sheet, server())
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}
        try await served(sheet)
        XCTAssertFalse(log("blocks").contains("event=openspot.panel.away"))

        runs.panelClosed()

        try await wait("away") { self.log("blocks").contains("event=openspot.panel.away") }
        XCTAssertEqual(log("blocks").filter { $0.hasPrefix("event=") }, ["event=openspot.panel.away"])
    }

    func testAServedCallThatPrintsNothingByItsLimitFailsAndStopsTheServer() async throws {
        try script(toml: TestSpot.command, server(answer: "[ \"$n\" != 1 ] || :"))
        let sheet = try sheet()
        sheet.pressCard()
        try await served(sheet)
        sheet.pressCard()
        try await wait("the held call") { self.log("blocks").contains("arg=press") }

        time += runs.runLimit + 1

        try await wait("the failed call") { sheet.calls.isEmpty && sheet.failure != nil }
        try await allEnded()
    }

    func testASwiftServerWhoseHelperStartsOpenspotWithProcessServesItsLaterCalls() async throws {
        runs.quit()
        let products = BuiltClient.url.deletingLastPathComponent().path
        runs = runs(environment: ownEnvironment.merging(["PATH": "\(products):/usr/bin:/bin"]) { _, new in new })
        takeCalls()
        let spot = folder.appendingPathComponent("swifty.spot", isDirectory: true)
        let source = spot.appendingPathComponent("main.swift")
        try FileManager.default.createDirectory(at: spot, withIntermediateDirectories: true)
        try """
        import Foundation
        Openspot.calls(call: { call in
            let file = "\(path("served"))"
            let old = (try? String(contentsOfFile: file, encoding: .utf8)) ?? ""
            try? (old + "\\(call.id) \\(getpid())\\n").write(toFile: file, atomically: true, encoding: .utf8)
            Openspot.frame("item=a\\ntitle=\\(call.word)", for: call)
            Openspot.end(call)
        })
        dispatchMain()
        """.write(to: source, atomically: true, encoding: .utf8)
        let helper = try XCTUnwrap(ProcessInfo.processInfo.environment["OPENSPOT_SWIFT"])
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/swiftc"), arguments: ["-module-name", "Spot", source.path, helper, "-o", spot.appendingPathComponent("swifty").path], limit: 300, base: TestEnvironment.values)
        try "main = \"swifty\"\nplaces = ['card', 'menubar']\n\(TestSpot.command)\n".write(to: spot.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        let sheet = try sheet("swifty")

        sheet.pressCard()
        try await wait("the first call") { self.log("served").count == 1 && sheet.calls.isEmpty }
        sheet.pressCard()
        try await wait("the second call") { self.log("served").count == 2 && sheet.calls.isEmpty }

        let served = log("served").map { $0.split(separator: " ").map(String.init) }
        XCTAssertEqual(served.map(\.first), ["0", "1"])
        XCTAssertEqual(Set(served.map(\.last)).count, 1)
    }

    func testAServerThatExitsFailsItsOpenCallAndTheNextWordStartsANewProcess() async throws {
        try script(toml: TestSpot.command, server(answer: "pkill -P $$ -f calls; exit 1"))
        let sheet = try sheet()
        sheet.pressCard()
        try await served(sheet)

        sheet.pressCard()
        try await wait("the failed call") { sheet.calls.isEmpty && sheet.failure != nil }
        try await wait("the end of the server") { sheet.liveActs.isEmpty }

        sheet.pressCard()
        try await wait("a new process") { self.pids().count == 2 }
    }
}
