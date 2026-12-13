import XCTest
@testable import OpenspotCore

final class ClipboardSpotTests: BuiltInCase {
    private var log: URL {
        root.appendingPathComponent("added")
    }

    func testACopyGoesToTheTimelineWithItsKeyInTheValueAndItsPeekAfterIt() async throws {
        try fake("openspot", """
        case "$1 $2" in
          "clipboard read") printf 'text=#FF3B30\\n\\nbox=color\\nrole=peek\\n\\ntext=hex\\nparent=color\\nvalue=#FF3B30\\n' ;;
          "timeline add") cat > '\(log.path)' ;;
        esac
        """)
        let place = SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots)
        let clipboard = try XCTUnwrap(try place.scan().scripts.first { $0.id == "clipboard" })

        _ = try await clipboard.answer("openspot.clipboard.change", input: "setting.history=true\n", timeout: 60)

        let blocks = TextBlock.blocks(in: try String(contentsOf: log, encoding: .utf8))
        XCTAssertEqual(blocks.map(\.firstLine), ["text=#FF3B30", "box=color", "text=hex"])
        XCTAssertEqual(blocks.first?.value("key")?.count, 16)
        XCTAssertNil(blocks.last?.value("key"))
    }

    func testTheSameValueCopiedInTwoAppsHasOneKey() async throws {
        let app = root.appendingPathComponent("app")
        try fake("openspot", """
        case "$1 $2" in
          "clipboard read") printf 'text=hi\\napp=%s\\n' "$(cat '\(app.path)')" ;;
          "timeline add") { cat; echo; } >> '\(log.path)' ;;
        esac
        """)
        let place = SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots)
        let clipboard = try XCTUnwrap(try place.scan().scripts.first { $0.id == "clipboard" })

        for name in ["com.apple.Safari", "ru.keepcoder.Telegram"] {
            try name.write(to: app, atomically: true, encoding: .utf8)
            _ = try await clipboard.answer("openspot.clipboard.change", input: "setting.history=true\n", timeout: 60)
        }

        let blocks = TextBlock.blocks(in: try String(contentsOf: log, encoding: .utf8))
        XCTAssertEqual(blocks.map { $0.value("app") }, ["com.apple.Safari", "ru.keepcoder.Telegram"])
        XCTAssertEqual(Set(blocks.map { $0.value("key") }).count, 1)
    }
}
