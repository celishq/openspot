import XCTest

final class StoreStatusTests: XCTestCase {
    private func status(verify: String, code: Int = 0, releases: String = "", reachable: Bool = true, toml: String = "", only ids: [String] = []) throws -> (code: Int32, output: String) {
        let root = try temporaryFolder()
        let store = root.appendingPathComponent("store", isDirectory: true)
        for id in ["clock", "paste"] {
            try "#!/bin/sh\n".writeScript(to: store.appendingPathComponent("\(id).spot/\(id).sh"), toml: "title = '\(id)'\n\(toml)")
        }
        let cli = root.appendingPathComponent("tools/openspot")
        try """
        #!/bin/sh
        case "$1 $2 $(basename "${3:-}" .spot)" in
          "spot verify paste") echo '\(verify)'; exit \(code) ;;
          "spot verify clock") echo 'Signed by @alice'; echo 'Version 2 of clock, 2026-12-23'; exit 0 ;;
          "store releases "*) \(reachable ? "" : "echo 'Openspot cannot reach the store.' >&2; exit 1") ;;
        esac
        cat <<'END'
        spot=clock
        title=Clock
        version=2
        state=approved
        event=1

        \(releases)
        END

        """.writeScript(to: cli)

        let script = Repo.root.appendingPathComponent("scripts/store-status.sh")
        let ran = try URL(fileURLWithPath: "/bin/sh").run([script.path, cli.path, store.path] + ids, environment: ["PATH": "/usr/bin:/bin"], in: root)
        return (ran.code, ran.output)
    }

    private func release(_ version: Int, _ state: String, reason: String? = nil) -> String {
        "spot=paste\ntitle=Paste\nversion=\(version)\nstate=\(state)\nevent=2" + (reason.map { "\nreason=\($0)" } ?? "")
    }

    private func line(verify: String = "Version 3 of paste, 2026-12-23", code: Int = 0, releases: String = "", toml: String = "") throws -> String {
        let ran = try status(verify: verify, code: code, releases: releases, toml: toml, only: ["paste"])
        XCTAssertEqual(ran.code, 0, ran.output)
        return ran.output
    }

    private func row(_ status: String, _ note: String) -> String {
        "paste".padding(toLength: 16, withPad: " ", startingAt: 0) + " " + status.padding(toLength: 10, withPad: " ", startingAt: 0) + " \(note)\n"
    }

    func testEachSpotOfTheStoreHasOneLine() throws {
        let ran = try status(verify: "Version 3 of paste, 2026-12-23", releases: release(3, "waiting"))

        XCTAssertEqual(ran.code, 0, ran.output)
        XCTAssertEqual(ran.output, "clock            approved   Version 2\n" + row("waiting", "Version 3"))
    }

    func testASignedVersionThatTheStoreLacksIsToPublish() throws {
        XCTAssertEqual(try line(), row("to publish", "Version 3 · not in the Store"))
        XCTAssertEqual(try line(releases: release(2, "approved")), row("to publish", "Version 3 · Store has Version 2"))
        XCTAssertEqual(try line(releases: release(2, "rejected", reason: "Too slow")), row("to publish", "Version 3 · Version 2 is rejected"))
    }

    func testAnAdminsDecisionShowsItsReason() throws {
        XCTAssertEqual(try line(releases: release(3, "rejected", reason: "Too slow")), row("rejected", "Version 3 · Too slow"))
        XCTAssertEqual(try line(releases: release(3, "removed")), row("removed", "Version 3"))
    }

    func testAChangedOrUnsignedSpotIsToSign() throws {
        let changed = "paste.spot does not pass. paste.js changed after the spot was signed."
        let unsigned = "paste.spot does not pass. paste.spot holds no proof, so no one signed it."

        XCTAssertEqual(try line(verify: changed, code: 1, releases: release(3, "approved")), row("to sign", "paste.js changed · Store has Version 3"))
        XCTAssertEqual(try line(verify: unsigned, code: 1), row("to sign", "not signed yet · not in the Store"))
    }

    func testASpotWhoseProgramIsMissingIsNotBuilt() throws {
        let missing = "paste.spot does not pass. paste is missing, so this is not the spot that was signed."

        XCTAssertEqual(try line(verify: missing, code: 1, toml: "main = \"paste\"\nbuild = \"make\""), row("not built", "paste is missing here · not in the Store"))
        XCTAssertEqual(try line(verify: missing, code: 1), row("to sign", "paste is missing · not in the Store"))
    }

    func testACheckoutOlderThanTheStoreIsBehind() throws {
        XCTAssertEqual(try line(releases: release(4, "approved")), row("behind", "Version 3 · Store has Version 4"))
    }

    func testAStoreThatCannotBeReadShowsNoStatus() throws {
        let ran = try status(verify: "Version 3 of paste, 2026-12-23", reachable: false)

        XCTAssertEqual(ran.code, 1)
        XCTAssertEqual(ran.output, "FAIL Openspot cannot reach the store.\n")
    }

    func testAnUnknownSpotFails() throws {
        let ran = try status(verify: "", only: ["nope"])

        XCTAssertEqual(ran.code, 1)
        XCTAssertEqual(ran.output, "FAIL The store has no spot nope.\n")
    }
}
