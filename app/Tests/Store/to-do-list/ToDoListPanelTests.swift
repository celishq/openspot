import XCTest
@testable import OpenspotCore

@MainActor
final class ToDoListPanelTests: PanelCase {
    func testToDoListOpensTodaysListOnReturnAndOnItsShortcut() async throws {
        let log = folder.appendingPathComponent("calls")
        let toml = try String(contentsOf: Repo.spot("to-do-list").appendingPathComponent("spot.toml"), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.hasPrefix("main =") && !$0.hasPrefix("build =") && !$0.hasPrefix("test =") }.joined(separator: "\n")
        try "#!/bin/sh\nwhile read -r line; do printf '%s\\n' \"$line\" >> '\(log.path)'; done\n".writeScript(to: spots.spotFile("to-do-list"), toml: toml)
        await openPanel()
        func opens() -> Int { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").components(separatedBy: "\n").filter { $0 == "arg=open" }.count }

        model.run(try XCTUnwrap(model.entries.first { $0.id == "to-do-list" }))
        try await wait("the call of Return") { opens() == 1 }
        model.press(GlobalKey(spot: "to-do-list", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "option+t")))))
        try await wait("the call of the shortcut") { opens() == 2 }

        XCTAssertNil(model.openSheetID)
        XCTAssertFalse(model.isHubOpen)
    }
}
