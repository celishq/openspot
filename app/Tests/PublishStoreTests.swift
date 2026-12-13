import XCTest

final class PublishStoreTests: XCTestCase {
    private func publish(failing: String? = nil) throws -> (root: URL, code: Int32, output: String, calls: [String]) {
        let root = try temporaryFolder()
        let store = root.appendingPathComponent("store", isDirectory: true)
        for id in ["clock", "paste", "ports"] {
            try "#!/bin/sh\n".writeScript(to: store.appendingPathComponent("\(id).spot/\(id).sh"), toml: "title = '\(id)'")
        }
        let calls = root.appendingPathComponent("calls")
        let cli = root.appendingPathComponent("tools/openspot")
        let fails = failing.map { "case \"$3\" in */\($0).spot) echo \"Openspot cannot reach the store.\" >&2; exit 1 ;; esac\n" } ?? ""
        try "#!/bin/sh\necho \"$*\" >> '\(calls.path)'\n\(fails)echo \"Published $(basename \"$3\" .spot) Version 1 to localhost.\"\n".writeScript(to: cli)
        let script = Repo.root.appendingPathComponent("scripts/publish-store.sh")

        let ran = try URL(fileURLWithPath: "/bin/sh").run([script.path, store.path], environment: ["PATH": "/usr/bin:/bin", "OPENSPOT_CLI": cli.path], in: root)

        let lines = ((try? String(contentsOf: calls, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        return (root, ran.code, ran.output, lines)
    }

    func testItPublishesEachSpotOfTheStoreFolderToTheStoreAndPrintsOneLineEach() throws {
        let ran = try publish()
        let store = ran.root.appendingPathComponent("store").path

        XCTAssertEqual(ran.code, 0, ran.output)
        XCTAssertEqual(ran.calls, ["clock", "paste", "ports"].map { "spot publish \(store)/\($0).spot --store" })
        XCTAssertEqual(ran.output, "ok   clock: Published clock Version 1 to localhost.\nok   paste: Published paste Version 1 to localhost.\nok   ports: Published ports Version 1 to localhost.\n")
    }

    func testOneSpotThatFailsNamesItsReasonAndTheRestStillPublish() throws {
        let ran = try publish(failing: "paste")

        XCTAssertEqual(ran.code, 1)
        XCTAssertEqual(ran.calls.count, 3)
        XCTAssertEqual(ran.output.split(separator: "\n").map(String.init), [
            "ok   clock: Published clock Version 1 to localhost.", "FAIL paste: Openspot cannot reach the store.", "ok   ports: Published ports Version 1 to localhost."
        ])
        XCTAssertEqual(try String(contentsOf: ran.root.appendingPathComponent(".temp/publish-store/paste.log"), encoding: .utf8), "Openspot cannot reach the store.\n")
    }
}
