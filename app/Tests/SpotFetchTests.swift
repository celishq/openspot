import XCTest
@testable import OpenspotCore

@MainActor
final class SpotFetchTests: SpotRunsCase {
    override func setUp() async throws {
        try await super.setUp()
        runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30)
        listen(CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path]), runs: runs))
    }

    private func fetching(uses: String = "uses = { network = '' }\n", _ fetch: String) throws -> SpotRun {
        let url = folder.spotFile("script", extension: "js")
        try """
        export default {
          async search({ "openspot.query": text }, env) {
            try {
              \(fetch)
            } catch (error) {
              return `item=${text}\\ntitle=${error.cause}\\ndetail=${error.message}\\n`
            }
          },
        }

        """.writeInline(to: url, toml: "\(uses)[on]\nsearch = true\n")
        return try sheet()
    }

    private func answer(_ url: String, status: Int = 200, body: String, headers: [String: String] = [:]) {
        FakeWeb.answers.withLock { $0[url] = .init(status: status, body: Data(body.utf8), headers: headers) }
    }

    private func titled(_ run: SpotRun, _ text: String) async throws -> String? {
        run.answer(text)
        try await wait("the answer to \(text)") { run.answers.map(\.run) == [text] }
        return run.answers.first?.title
    }

    func testAFetchGivesTheStatusTheHeadersAndTheBody() async throws {
        answer("https://fetch.test/one", status: 201, body: "hello", headers: ["Content-Type": "text/plain"])
        let sheet = try fetching("""
        const answer = await env.fetch(`https://fetch.test/${text}`)
        return `item=${text}\\ntitle=${answer.status} ${answer.ok} ${answer.headers.get("content-type")} ${await answer.text()}\\n`
        """)

        let title = try await titled(sheet, "one")

        XCTAssertEqual(title, "201 true text/plain hello")
    }

    func testJSONReadsTheBody() async throws {
        answer("https://fetch.test/json", body: #"{"usd":{"eur":0.9}}"#)
        let sheet = try fetching("""
        const rates = await (await env.fetch("https://fetch.test/json")).json()
        return `item=${text}\\ntitle=${rates.usd.eur}\\n`
        """)

        let title = try await titled(sheet, "json")

        XCTAssertEqual(title, "0.9")
    }

    func testTheMethodAndTheHeadersReachTheServer() async throws {
        answer("https://fetch.test/post", body: "ok")
        let sheet = try fetching("""
        const answer = await env.fetch("https://fetch.test/post", { method: "POST", headers: { "X-Key": "k1" }, body: "sent" })
        return `item=${text}\\ntitle=${await answer.text()}\\n`
        """)

        let title = try await titled(sheet, "post")

        XCTAssertEqual(title, "ok")
        let asked = FakeWeb.asked.withLock { $0.last { $0.url?.absoluteString == "https://fetch.test/post" } }
        XCTAssertEqual(asked?.httpMethod, "POST")
        XCTAssertEqual(asked?.value(forHTTPHeaderField: "X-Key"), "k1")
    }

    func testAnAnswerIsReadUpToItsLimitAndAFetchOverItOrOffTheWebFailsWithItsCause() async throws {
        answer("https://fetch.test/big", body: String(repeating: "a", count: Fetch.mostLimit + 1))
        answer("https://fetch.test/page", body: String(repeating: "a", count: 3 << 20))
        let sheet = try fetching("""
        const url = text === "file" ? "file:///etc/hosts" : `https://fetch.test/${text}`
        const body = await (await env.fetch(url)).text()
        return `item=${text}\\ntitle=${body.length}\\n`
        """)
        let cases = [("big", "limit"), ("file", "unavailable"), ("page", String(3 << 20))]

        for (text, title) in cases {
            let shown = try await titled(sheet, text)
            XCTAssertEqual(shown, title, text)
        }
    }

    func testAnAnswerThatNeverComesFailsAsTimeoutAfterTheWait() async throws {
        runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 0.3)
        let sheet = try fetching("""
        await env.fetch("https://fetch.test/never")
        return `item=${text}\\ntitle=read\\n`
        """)

        let title = try await titled(sheet, "never")

        XCTAssertEqual(title, "timeout")
    }

    func testAFetchOfASpotWithoutTheNetworkUseIsRefused() async throws {
        answer("https://fetch.test/careful", body: "ok")
        let sheet = try fetching(uses: "", """
        await env.fetch("https://fetch.test/careful")
        return `item=${text}\\ntitle=read\\n`
        """)

        let title = try await titled(sheet, "careful")

        XCTAssertEqual(title, "refused")
    }

    func testSignInTrueReachesTheAppAndASpotWithNoAccountFailsAsSignedOut() async throws {
        answer("https://fetch.test/signed", body: "ok")
        let sheet = try fetching(uses: "uses = { network = '' }\n[authorize]\n\"fetch.test\" = \"\"\n", """
        await env.fetch("https://fetch.test/signed", { method: "POST", body: "q", authorize: true })
        return `item=${text}\\ntitle=read\\n`
        """)

        let title = try await titled(sheet, "signed")

        XCTAssertEqual(title, "no-account")
    }

    func testASignInThatIsNotABooleanIsATypeError() async throws {
        let sheet = try fetching("""
        try {
          await env.fetch("https://fetch.test/typed", { authorize: "yes" })
        } catch (error) {
          return `item=${text}\\ntitle=${error.name}\\n`
        }
        """)

        let title = try await titled(sheet, "typed")

        XCTAssertEqual(title, "TypeError")
    }

    func testTheAnalyticsSpotShowsEachEventAndTheReasonOfARefusal() async throws {
        let places = AppPlaces.test(["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path])
        try places.account.keep(try DemoAccount.alice.key())
        listen(CommandAPI(mac: Mac(), places: places, app: FakeRunningApp(), runs: runs))
        let spot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("admin/analytics.spot")
        try FileManager.default.copyItem(at: spot, to: folder.appendingPathComponent("analytics.spot"))
        let analytics = try sheet("analytics").spot
        let day = Date().formatted(.iso8601.year().month().day())
        answer("https://api.openspot.sh/analytics/sql", body: #"{"meta":[],"data":[{"event":"site.download","source":"website","day":"\#(day) 00:00:00","count":"40","recent":"2"}],"rows":1}"#)
        let rows = try await runs.answer(of: analytics, ScriptEntry.show.name, limit: 10)
        answer("https://api.openspot.sh/analytics/sql", status: 403, body: #"{"error":"The key ab is not an admin."}"#)
        let refused = try await runs.answer(of: analytics, ScriptEntry.show.name, limit: 10)

        let blocks = TextBlock.blocks(in: rows)
        XCTAssertEqual(blocks.first?.value("detail"), "2 downloads in 24 h")
        XCTAssertEqual(blocks.first { $0.firstLine == "text=event-site.download-counts" }?.value("value"), "1 a day → 2 today")
        XCTAssertEqual(TextBlock.blocks(in: refused).map { $0.value("detail") }, ["The key ab is not an admin."])
        XCTAssertTrue(FakeWeb.asked.withLock { $0.last }?.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true)
    }

    func testTheAnalyticsSpotAnswersWhatTheServerAnswersForTheSameUsage() async throws {
        struct Answer: Decodable { let status: Int, body: String }
        struct Vector: Decodable { let now: Double, body: String, answer: Answer, frame: String }
        let places = AppPlaces.test(["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path])
        try places.account.keep(try DemoAccount.alice.key())
        listen(CommandAPI(mac: Mac(), places: places, app: FakeRunningApp(), runs: runs))
        let source = Repo.root.appendingPathComponent("admin/analytics.spot")
        let script = try String(contentsOf: source.appendingPathComponent("analytics.js"), encoding: .utf8)
        let lines = try String(contentsOf: Repo.root.appendingPathComponent("app/Tests/Vectors/analytics.jsonl"), encoding: .utf8).split(separator: "\n")
        let vectors = try lines.map { try JSONDecoder().decode(Vector.self, from: Data($0.utf8)) }
        XCTAssertGreaterThan(vectors.count, 5)

        for (index, vector) in vectors.enumerated() {
            let place = folder.appendingPathComponent("analytics-\(index).spot")
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: source.appendingPathComponent(Manifest.fileName), to: place.appendingPathComponent(Manifest.fileName))
            let clock = "const Real = Date\nglobalThis.Date = class extends Real { constructor(...given) { given.length ? super(...given) : super(\(Int(vector.now))) } static now() { return \(Int(vector.now)) } }\n"
            try (clock + script).write(to: place.appendingPathComponent("analytics.js"), atomically: true, encoding: .utf8)
            let analytics = try sheet("analytics-\(index)").spot
            answer("https://api.openspot.sh/analytics/sql", status: vector.answer.status, body: vector.answer.body)
            let word = try XCTUnwrap(vector.body.split(separator: "\n").first?.split(separator: "=").last.map(String.init))
            let input = vector.body.split(separator: "\n").dropFirst().map { "\($0)\n" }.joined()

            let frame = try await runs.answer(of: analytics, word, input: input, limit: 10)

            XCTAssertEqual(frame, vector.frame, "vector \(index): \(vector.body)")
        }
    }

    func testAnAddressThatIsNotTheWebFails() async throws {
        let sheet = try fetching("""
        await env.fetch("file:///etc/hosts")
        return `item=${text}\\ntitle=read\\n`
        """)

        let title = try await titled(sheet, "file")

        XCTAssertEqual(title, "unavailable")
    }
}
