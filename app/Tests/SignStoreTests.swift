import XCTest

final class SignStoreTests: XCTestCase {
    private func sign(verified: [String], testsPass: Bool, only ids: [String] = []) throws -> (code: Int32, output: String, calls: [String], tested: String) {
        let root = try temporaryFolder()
        let scripts = root.appendingPathComponent("scripts", isDirectory: true)
        for id in ["clock", "paste"] {
            try "#!/bin/sh\n".writeScript(to: root.appendingPathComponent("store/\(id).spot/\(id).sh"), toml: "title = '\(id)'")
        }
        try FileManager.default.createDirectory(at: scripts, withIntermediateDirectories: true)
        for script in ["sign-store.sh", "store-ids.sh"] {
            try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("scripts/\(script)"), to: scripts.appendingPathComponent(script))
        }
        try "#!/bin/sh\n".writeScript(to: scripts.appendingPathComponent("spot-build.sh"))
        try "store-test:\n\t@echo '$(S)' > tested\n\t@\(testsPass ? "true" : "false")\n".write(to: root.appendingPathComponent("Makefile"), atomically: true, encoding: .utf8)
        let calls = root.appendingPathComponent("calls")
        let cli = root.appendingPathComponent("tools/openspot")
        let signed = verified.map { "*/\($0).spot) exit 0 ;; " }.joined()
        try """
        #!/bin/sh
        echo "$2 $(basename "$3" .spot)" >> '\(calls.path)'
        [ "$2" = verify ] || { touch "$3/signed"; exit 0; }
        [ -f "$3/signed" ] && exit 0
        case "$3" in \(signed)*) exit 1 ;; esac

        """.writeScript(to: cli)

        let ran = try URL(fileURLWithPath: "/bin/sh").run([scripts.appendingPathComponent("sign-store.sh").path, cli.path, ""] + ids, environment: ["PATH": "/usr/bin:/bin"], in: root)

        let lines = ((try? String(contentsOf: calls, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        return (ran.code, ran.output, lines, (try? String(contentsOf: root.appendingPathComponent("tested"), encoding: .utf8)) ?? "")
    }

    func testAFailedTestOfASpotSignsNothing() throws {
        let ran = try sign(verified: [], testsPass: false)

        XCTAssertEqual(ran.code, 1)
        XCTAssertEqual(ran.calls, ["verify clock", "verify paste"])
        XCTAssertTrue(ran.output.contains("Nothing is signed."), ran.output)
    }

    func testOnlyTheSpotsToSignAreTestedAndThenSigned() throws {
        let ran = try sign(verified: ["clock"], testsPass: true)

        XCTAssertEqual(ran.code, 0, ran.output)
        XCTAssertEqual(ran.tested, "paste\n")
        XCTAssertEqual(ran.calls.filter { $0.hasPrefix("publish") }, ["publish paste"])
    }

    func testAStoreWithNothingToSignRunsNoTest() throws {
        let ran = try sign(verified: ["clock", "paste"], testsPass: false)

        XCTAssertEqual(ran.code, 0, ran.output)
        XCTAssertEqual(ran.tested, "")
    }

    func testAListSignsAndTestsOnlyItsSpots() throws {
        let ran = try sign(verified: [], testsPass: true, only: ["paste"])

        XCTAssertEqual(ran.code, 0, ran.output)
        XCTAssertEqual(ran.tested, "paste\n")
        XCTAssertEqual(ran.calls.filter { $0.hasSuffix("clock") }, [])
        XCTAssertEqual(ran.calls.filter { $0.hasPrefix("publish") }, ["publish paste"])
    }

    func testAListWithAnUnknownSpotSignsNothing() throws {
        let ran = try sign(verified: [], testsPass: true, only: ["paste", "nope"])

        XCTAssertEqual(ran.code, 1)
        XCTAssertEqual(ran.calls, [])
        XCTAssertEqual(ran.output, "FAIL The store has no spot nope. Nothing is signed.\n")
    }
}
