import XCTest
@testable import OpenspotCore

@MainActor
final class SiteProxyTests: SpotRunsCase {
    private var site: LocalSite!
    private var port: UInt16 = 0

    override func setUp() async throws {
        try await super.setUp()
        site = try LocalSite()
        try await wait("the port of the site") { self.site.port != nil }
        port = try XCTUnwrap(site.port)
    }

    override func tearDown() async throws {
        site.stop()
        try await super.tearDown()
    }

    private func pass() throws -> SiteProxy.Pass {
        try XCTUnwrap(SiteProxy.shared.pass(for: ["127.0.0.1"]))
    }

    private func curl(_ arguments: String..., through pass: SiteProxy.Pass) async throws -> String {
        try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/curl"), arguments: ["-s", "-m", "20", "--noproxy", ""] + arguments, limit: 60, base: environment.merging(pass.variables) { _, new in new })
    }

    func testAJobThatARunLeftReachesItsSitesUntilItEnds() async throws {
        let toml = "title = 'Script'\n[actions.start]\n[uses.network]\n\"127.0.0.1\" = 'Reads the test site.'"
        try script(toml: toml, """
        (
          while [ ! -f "$OPENSPOT_DATA/gate" ]; do sleep 0.05; done
          curl -s -m 20 --noproxy '' http://127.0.0.1:\(port)/job > "$OPENSPOT_DATA/part"
          mv "$OPENSPOT_DATA/part" "$OPENSPOT_DATA/answer"
        ) > /dev/null 2>&1 &
        printf 'text=%s\\n' "$OPENSPOT_DATA"
        """)
        let spot = try XCTUnwrap(try scanned().scripts.first)

        let said = try await runs.answer(of: spot, "start")
        let data = URL(fileURLWithPath: try XCTUnwrap(TextBlock.blocks(in: said).first?.value("text")))
        FileManager.default.createFile(atPath: data.appendingPathComponent("gate").path, contents: Data())

        let answer = data.appendingPathComponent("answer").path
        try await wait("the answer of the job") { FileManager.default.fileExists(atPath: answer) }
        XCTAssertEqual(try String(contentsOfFile: answer, encoding: .utf8), "ok\n")
    }

    func testRunsThatNeverStartKeepNoPass() async throws {
        let kept = try pass()
        defer { SiteProxy.shared.end(kept) }
        let sandbox = Sandbox(uses: [.network], sites: ["127.0.0.1"])

        for turn in 0..<SiteProxy.passLimit * 2 {
            let process = ScriptProcess(url: URL(fileURLWithPath: "/usr/bin/true"), sandbox: sandbox, base: environment, folder: folder.appendingPathComponent("missing"))
            let ended = expectation(description: "the end of run \(turn)")
            process.onGroupEnd { ended.fulfill() }
            if turn.isMultiple(of: 2) { process.stop() }
            let frames = process.start()
            await fulfillment(of: [ended], timeout: 30)
            withExtendedLifetime(frames) {}
        }

        let answer = try await curl("http://127.0.0.1:\(port)/", through: kept)
        XCTAssertEqual(answer, "ok\n")
    }

    func testTheSiteGetsTheAddressAsItWasWritten() async throws {
        let pass = try pass()
        defer { SiteProxy.shared.end(pass) }

        for path in ["/a%2Fb%20c/", "/a/?q=%26x&y=1", "", "?q=1"] {
            _ = try await curl("--globoff", "--path-as-is", "http://127.0.0.1:\(port)\(path)", through: pass)
        }

        XCTAssertEqual(site.requests.compactMap { $0.components(separatedBy: "\r\n").first }, ["GET /a%2Fb%20c/ HTTP/1.1", "GET /a/?q=%26x&y=1 HTTP/1.1", "GET / HTTP/1.1", "GET /?q=1 HTTP/1.1"])
    }

    func testEachRequestOfAClientIsChecked() async throws {
        let pass = try pass()
        defer { SiteProxy.shared.end(pass) }

        let answers = try await curl("http://127.0.0.1:\(port)/one", "http://blocked.test/two", through: pass)

        XCTAssertEqual(answers, "ok\nOpenspot keeps this spot from reaching blocked.test. Add it to [uses.network] in its spot.toml.\n")
        XCTAssertEqual(site.requests.count, 1)
    }

    func testAConnectionSaysItClosesAndCarriesNoHeaderOfItsOwn() async throws {
        let pass = try pass()
        defer { SiteProxy.shared.end(pass) }

        _ = try await curl("-H", "Connection: keep-alive, X-Hop", "-H", "X-Hop: 1", "-H", "Upgrade: h2c", "-H", "X-Kept: 1", "http://127.0.0.1:\(port)/", through: pass)

        let lines = try XCTUnwrap(site.requests.first).lowercased().components(separatedBy: "\r\n")
        XCTAssertEqual(lines.filter { $0.hasPrefix("connection:") }, ["connection: close"])
        XCTAssertEqual(lines.filter { line in ["x-hop:", "upgrade:", "proxy-"].contains(where: line.hasPrefix) }, [])
        XCTAssertTrue(lines.contains("x-kept: 1"))
    }
}
