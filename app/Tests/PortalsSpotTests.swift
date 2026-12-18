import XCTest
@testable import OpenspotCore

final class PortalsSpotTests: RepoSpotsCase {
    private func portal(in folder: URL) throws -> Spot {
        let script = """
        #!/bin/sh
        if [ "$1 $2" = 'spot browse' ]; then
          case "$3" in
            https://up.test) printf 'frame=\\n\\nitem=cities\\ntitle=Cities\\ndetail=The time around the world\\nicon=globe\\naction=spot add https://up.test/spots/cities\\n' ;;
            *) echo "down.test cannot be reached: Could not connect to the server." >&2; exit 1 ;;
          esac
          exit 0
        fi
        if [ "$1 $2" = 'spot add' ]; then
          printf '%s\\n' "$*" >> '\(folder.path)/added'
          echo 'Added home-clocks.'
          exit 0
        fi
        if [ "$1 $2" = 'panel top' ]; then
          printf '%s\\n' "$*" >> '\(folder.path)/placed'
          exit 0
        fi
        \(Self.fakeOpenspot(in: folder))

        """
        try script.writeScript(to: folder.appendingPathComponent("tools/openspot"))
        return try XCTUnwrap(try scan.spots.first { $0.name == "Portals" })
    }

    @MainActor
    private static func text(_ spot: Spot, _ word: String, _ input: String) async throws -> String {
        try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: spot, word, input: input, limit: 30)
    }

    private static func answer(_ spot: Spot, _ word: String, _ input: String) async throws -> Frame {
        Frame(known: try await text(spot, word, input))
    }

    func testTypingAServerListsItsSpotsEachOpeningItsPageAndTheSheetKeepsThem() async throws {
        try await withPrivateHome { folder in
            let portal = try self.portal(in: folder)

            let empty = try await Self.answer(portal, "show", "")
            let typed = try await Self.answer(portal, "search", "input.openspot.query=https://up.test\n")
            let kept = try await Self.answer(portal, "show", "")

            XCTAssertEqual(empty.items.map(\.run), [])
            XCTAssertEqual(typed.items.map(\.title), ["Cities"])
            XCTAssertEqual(typed.items.first?.fields.first { $0.key == "action" }?.value, "route push https://up.test/spots/cities")
            XCTAssertEqual(kept.items.map(\.title), ["Cities"])
        }
    }

    func testAServerThatCannotBeReachedSaysWhyAndIsNotKept() async throws {
        try await withPrivateHome { folder in
            let portal = try self.portal(in: folder)

            let typed = try await Self.answer(portal, "search", "input.openspot.query=https://down.test\n")
            let kept = try await Self.answer(portal, "show", "")

            XCTAssertEqual(typed.items.first?.subtitle, "down.test cannot be reached: Could not connect to the server.")
            XCTAssertEqual(kept.items.map(\.run), [])
        }
    }

    func testThePageOfAPortalNamesWhereItRunsAndOffersItsTitleAsTheName() async throws {
        try await withPrivateHome { folder in
            let portals = try self.portal(in: folder)

            let text = try await Self.text(portals, "show", "input.openspot.route=https://up.test/spots/cities\n")
            let blocks = TextBlock.blocks(in: text)

            XCTAssertEqual(blocks.first?.value("title"), "Cities")
            XCTAssertEqual(blocks.first { $0.fields.first == .init(key: "text", value: "about-detail") }?.value("value"), "Runs on up.test. Each word you give it, with what you type or pick, goes there.")
            XCTAssertEqual(blocks.first { $0.fields.first == .init(key: "field", value: "name") }?.value("value"), "Cities")
            XCTAssertNotNil(blocks.first { $0.fields.first == .init(key: "button", value: "create") })
        }
    }

    func testCreateMakesASpotOfThePortalUnderItsNameAndPutsItFirstOnThePanel() async throws {
        try await withPrivateHome { folder in
            let portals = try self.portal(in: folder)

            _ = try await Self.text(portals, "create", "input.name=Home clocks\ninput.openspot.route=https://up.test/spots/cities\n")

            XCTAssertEqual(try self.read("added", in: folder), "spot add https://up.test/spots/cities --name Home clocks --yes\n")
            XCTAssertEqual(try self.read("placed", in: folder), "panel top home-clocks --select\n")
        }
    }
}
