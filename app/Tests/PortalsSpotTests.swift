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

    func testReturnOnPortalsOpensItsSheet() async throws {
        try await withPrivateHome { folder in
            let portals = try self.portal(in: folder)

            XCTAssertEqual(portals.mainAct, .sheet)
        }
    }

    func testAddingAServerKeepsItAndGoesBackToAListOfItsPortals() async throws {
        try await withPrivateHome { folder in
            let portals = try self.portal(in: folder)

            let empty = try await Self.answer(portals, "show", "")
            let added = try await Self.text(portals, "connect", "input.server=https://up.test/\n")
            let listed = try await Self.answer(portals, "show", "")

            XCTAssertEqual(empty.items.map(\.title), ["Add a server…"])
            XCTAssertEqual(empty.items.first?.subtitle, "A server runs portals: spots you make your own")
            XCTAssertEqual(added, "")
            XCTAssertEqual(try self.read("routes", in: folder), "route back\n")
            XCTAssertEqual(listed.items.map(\.title), ["Cities", "Add a server…"])
            XCTAssertEqual(listed.items.first?.fields.first { $0.key == "action" }?.value, "route push https://up.test/spots/cities")
        }
    }

    func testAServerThatCannotBeReachedSaysWhyInTheFormAndIsNotKept() async throws {
        try await withPrivateHome { folder in
            let portals = try self.portal(in: folder)

            let refused = try await Self.text(portals, "connect", "input.server=https://down.test\n")
            let listed = try await Self.answer(portals, "show", "")

            XCTAssertEqual(refused, "error=down.test cannot be reached: Could not connect to the server.\n")
            XCTAssertEqual(listed.items.map(\.title), ["Add a server…"])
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
            XCTAssertEqual(try self.read("routes", in: folder), "route close\n")
        }
    }
}
