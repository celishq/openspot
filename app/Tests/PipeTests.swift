import XCTest
@testable import OpenspotCore

@MainActor
final class PipeTests: SpotRunsCase {
    private var client: URL!

    override func setUp() async throws {
        try await super.setUp()
        client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        takeCalls()
    }

    private func filter() throws {
        try script("filter", toml: """
        [actions.copy]
        inputs.data = { type = 'pipe', required = true }
        outputs.data = 'pipe'
        [actions.ignore]
        inputs.data = 'pipe'
        [actions.plain]
        [actions.emit]
        outputs.data = 'pipe'
        [actions.swift]
        inputs.data = { type = 'pipe', required = true }
        outputs.data = 'pipe'
        """, log: "filter-log", """
        case "$1" in
          swift) PATH='\(client.deletingLastPathComponent().path)':$PATH '\(caller.path)' ;;
          copy) '\(client.path)' pipe in | cat | '\(client.path)' pipe out ;;
          ignore) true ;;
          plain) '\(client.path)' pipe in > /dev/null 2> '\(path("pipe-errors"))'; echo $? >> '\(path("pipe-done"))' ;;
          emit) printf abc | '\(client.path)' pipe out 2> '\(path("pipe-errors"))'; echo $? >> '\(path("pipe-done"))' ;;
        esac
        """)
    }

    private var caller: URL {
        folder.spotFile("filter").deletingLastPathComponent().appendingPathComponent("caller")
    }

    private func asker(binds: String = "filter = { spot = 'filter' }", _ line: String) throws {
        try script("asker", toml: "\(TestSpot.command)\n[bindings]\n\(binds)", log: "asker-log", "\(line) 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")
    }

    private func press() async throws {
        _ = try scanned()
        let asker = try XCTUnwrap(runs.byID["asker"])
        asker.pressCard()
        try await wait("the end of the run") { self.log("done").count == 1 && asker.calls.isEmpty }
    }

    private var bytes: Data {
        Data((0..<1024).flatMap { _ in (0...255).map(UInt8.init) })
    }

    func testABoundActionPipesEachByteFromTheCallersStdinToItsStdout() async throws {
        try bytes.write(to: URL(fileURLWithPath: path("given")))
        try filter()
        try asker("'\(client.path)' run filter.copy < '\(path("given"))' > '\(path("out"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: path("out"))), bytes)
    }

    func testASwiftProgramThatStartsOpenspotAsItsPageShowsKeepsItsRun() async throws {
        let shown = try XCTUnwrap(RepoDoc("docs/further/swift.md").fences.first { $0.language.hasPrefix("swift") && $0.text.contains("posix_spawnp") })
        try filter()
        let source = try temporaryFolder().appendingPathComponent("caller.swift")
        try (shown.text + "let given = openspot([\"pipe\", \"in\"])\nexit(openspot([\"pipe\", \"out\"], input: given.output).status)\n").write(to: source, atomically: true, encoding: .utf8)
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/swiftc"), arguments: [source.path, "-o", caller.path], limit: 300, base: TestEnvironment.values)
        try bytes.write(to: URL(fileURLWithPath: path("given")))
        try asker("'\(client.path)' run filter.swift < '\(path("given"))' > '\(path("out"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: path("out"))), bytes)
    }

    func testAnInlineSpotPipesBytesThroughABoundActionOfEnv() async throws {
        try filter()
        try """
        export default {
          async go(input, env) {
            const sent = new Uint8Array(1024).map((_, at) => at % 256)
            const back = await env.filter.copy({ data: sent }, { bytes: true })
            const values = await env.filter.copy({ data: sent })
            return { said: [back instanceof Uint8Array, back.length, back[255], back[256], JSON.stringify(values)].join("|") }
          },
        }

        """.writeInline(to: folder.spotFile("asker", extension: "js"), toml: "[bindings]\nfilter = { spot = 'filter' }\n[actions.go]\noutputs.said = 'text'")
        let asker = try XCTUnwrap(try scanned().scripts.first { $0.id == "asker" })

        let text = try await runs.answer(of: asker, "go", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "said", value: "true|1024|255|0|{}")], text)
    }

    func testAPipeThroughASpotThatIsNotBoundIsRefused() async throws {
        try filter()
        try asker(binds: "", "'\(client.path)' run filter.copy < /dev/null")

        try await press()

        XCTAssertEqual(log("done"), ["2"])
        XCTAssertEqual(log("errors"), ["Asker has no binding filter. Add it to the [bindings] of its spot.toml, such as filter = { spot = \"<id>\" }."])
        XCTAssertEqual(log("filter-log"), [])
    }

    func testPipeInFailsInAnActionWithNoPipe() async throws {
        try filter()
        try asker("'\(client.path)' run filter.plain")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(log("pipe-done"), ["2"])
        XCTAssertEqual(log("pipe-errors"), ["plain has no pipe input in this call. Declare one in its spot.toml, such as inputs.picture = \"pipe\", and run it with openspot run."])
    }

    func testPipeOutRefusesACallerWhoseStdoutIsATerminal() async throws {
        var main: Int32 = -1
        var side: Int32 = -1
        XCTAssertEqual(openpty(&main, &side, nil, nil, nil), 0)
        let terminal = FileHandle(fileDescriptor: main, closeOnDealloc: true)
        let screen = FileHandle(fileDescriptor: side, closeOnDealloc: true)
        try filter()
        try asker("'\(client.path)' run filter.emit > '\(String(cString: ttyname(side)))'")

        try await press()
        _ = (terminal, screen)

        XCTAssertEqual(log("pipe-done"), ["1"])
        XCTAssertEqual(log("pipe-errors"), ["Openspot cannot write a stream of bytes to the terminal. Name a file, or pipe it to a command."])
    }

    func testAnActionThatNeverReadsItsPipeEndsTheCallCleanly() async throws {
        try filter()
        try asker("head -c 4000000 /dev/zero | '\(client.path)' run filter.ignore > '\(path("out"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(log("filter-log"), ["ignore"])
        try await allEnded()
    }

    func testAReaderThatQuitsEarlyEndsTheChain() async throws {
        try Data(count: 4_000_000).write(to: URL(fileURLWithPath: path("given")))
        try filter()
        try asker("'\(client.path)' run filter.copy < '\(path("given"))' | head -c 10 > '\(path("out"))'")

        try await press()

        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: path("out"))), Data(count: 10))
        try await allEnded()
    }

    func testASlowReaderHoldsBackTheWholeChainAndGetsEveryByte() async throws {
        takeCalls(limits: CommandConnection.Limits(output: 65_536))
        let given = Data((0..<4_000_000).map { UInt8(truncatingIfNeeded: $0 &* 7) })
        try given.write(to: URL(fileURLWithPath: path("given")))
        try filter()
        try asker("'\(client.path)' run filter.copy < '\(path("given"))' | dd bs=512 of='\(path("out"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: path("out"))), given)
        try await allEnded()
    }
}
