import XCTest
@testable import OpenspotCore

final class RemoteSpotsSpotTests: RepoSpotsCase {
    private func remoteSpots(in folder: URL) throws -> Spot {
        let script = """
        #!/bin/sh
        if [ "$1 $2" = 'spot browse' ]; then
          case "$3" in
            https://up.test/spots/weather) printf 'item=https://up.test/spots/weather\\ntitle=Weather\\n\\nfield=setting.city\\ntitle=City\\ntype=text\\nvalue=Berlin\\n' ;;
            https://up.test/spots/cities) printf 'item=https://up.test/spots/cities\\ntitle=Cities\\ndetail=The time around the world\\n' ;;
            https://up.test | https://up.test/ | up.test | up.test/) printf 'frame=\\ntitle=up.test\\n\\nitem=https://up.test/spots/cities\\ntitle=Cities\\ndetail=The time around the world\\nicon=globe\\n' ;;
            one.test | two.test)
              mine=${3%.test}
              other=$([ "$mine" = one ] && echo two || echo one)
              touch '\(folder.path)/'"$mine"
              tries=0
              while [ ! -e '\(folder.path)/'"$other" ] && [ "$tries" -lt 50 ]; do sleep 0.1; tries=$((tries + 1)); done
              [ -e '\(folder.path)/'"$other" ] || { echo "$3 was browsed alone." >&2; exit 1; }
              printf 'frame=\\ntitle=%s\\n\\nitem=https://%s/spots/cities\\ntitle=Cities\\n' "$3" "$3"
              ;;
            *) echo "down.test cannot be reached: Could not connect to the server." >&2; exit 1 ;;
          esac
          exit 0
        fi
        if [ "$1 $2" = 'spot list' ]; then
          cat '\(folder.path)/mine' 2>/dev/null
          exit 0
        fi
        if [ "$1 $2" = 'spot add' ]; then
          printf '%s\\n' "$*" >> '\(folder.path)/added'
          printf '\\nitem=home-clocks\\ntitle=%s\\nremote=%s\\n' "$5" "$3" >> '\(folder.path)/mine'
          echo 'Added a spot.'
          exit 0
        fi
        if [ "$1 $2" = 'spot remove' ]; then
          printf '%s\\n' "$*" >> '\(folder.path)/removed'
          exit 0
        fi
        if [ "$1 $2" = 'setting set' ]; then
          printf '%s\\n' "$*" >> '\(folder.path)/set'
          exit 0
        fi
        if [ "$1" = server ]; then
          kept='\(folder.path)/servers'
          host=${3#*://}
          host=${host%%/*}
          case "$2" in
            list) [ ! -f "$kept" ] || awk '{ print "item=" $1; if ($2 != "") print "authorize=true"; print "" }' "$kept" ;;
            add) { [ ! -f "$kept" ] || grep -v "^$host\\( \\|$\\)" "$kept"; printf '%s%s\\n' "$host" "${4:+ $4}"; } > "$kept.new"; mv "$kept.new" "$kept" ;;
            remove) { [ ! -f "$kept" ] || grep -v "^$host\\( \\|$\\)" "$kept"; } > "$kept.new"; mv "$kept.new" "$kept" ;;
          esac
          exit 0
        fi
        if [ "$1 $2" = 'panel top' ]; then
          printf '%s\\n' "$*" >> '\(folder.path)/placed'
          exit 0
        fi
        \(Self.fakeOpenspot(in: folder))

        """
        try script.writeScript(to: folder.appendingPathComponent("tools/openspot"))
        return try XCTUnwrap(try scan.spots.first { $0.name == "Remote spots" })
    }

    @MainActor
    private static func text(_ spot: Spot, _ word: String, _ input: String) async throws -> String {
        try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: spot, word, input: input, limit: 30)
    }

    private static func answer(_ spot: Spot, _ word: String, _ input: String) async throws -> Frame {
        Frame(known: try await text(spot, word, input))
    }

    func testReturnOnRemoteSpotsOpensItsSheet() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)

            XCTAssertEqual(remoteSpots.mainAct, .sheet)
        }
    }

    func testAddingAServerTypedWithoutItsSchemeKeepsItAndOpensItsSpots() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)

            let empty = try await Self.answer(remoteSpots, "show", "")
            let added = try await Self.text(remoteSpots, "connect", "input.server=up.test/\n")
            let servers = try await Self.answer(remoteSpots, "show", "")

            XCTAssertEqual(empty.items, [])
            XCTAssertEqual(added, "")
            XCTAssertEqual(try self.read("routes", in: folder), "route push up.test --replace\n")
            XCTAssertEqual(servers.items.map(\.title), ["up.test", "Add a server…"])
            XCTAssertEqual(servers.items.first?.subtitle, "1 spot")
            XCTAssertEqual(servers.items.first?.fields.first { $0.key == "action" }?.value, "route push up.test")
        }
    }

    func testAServerIsKeptByTheHostThatItsSpotsNameSoTypingItAgainAddsNoRow() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)

            _ = try await Self.text(remoteSpots, "connect", "input.server=https://up.test/\n")
            _ = try await Self.text(remoteSpots, "connect", "input.server=up.test\n")
            let servers = try await Self.answer(remoteSpots, "show", "")

            XCTAssertEqual(try self.read("servers", in: folder), "up.test\n")
            XCTAssertEqual(try self.read("routes", in: folder), "route push up.test --replace\nroute push up.test --replace\n")
            XCTAssertEqual(servers.items.map(\.run), ["up.test", "add"])
        }
    }

    func testAServerPageListsItsSpotsWithHowManyYouAddedAndASpotPageNamesThem() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)
            try "item=home-clocks\ntitle=Home clocks\nremote=https://up.test/spots/cities\n\nitem=work-clocks\ntitle=Work clocks\nremote=https://up.test/spots/cities\n\nitem=links\ntitle=Links\n".write(to: folder.appendingPathComponent("mine"), atomically: true, encoding: .utf8)

            let server = try await Self.answer(remoteSpots, "show", "input.openspot.route=https://up.test\n")
            let page = TextBlock.blocks(in: try await Self.text(remoteSpots, "show", "input.openspot.route=https://up.test/spots/cities\n"))

            XCTAssertEqual(server.items.map(\.title), ["Cities"])
            XCTAssertEqual(server.items.first?.subtitle, "The time around the world · 2 added")
            XCTAssertEqual(server.items.first?.fields.first { $0.key == "action" }?.value, "route push https://up.test/spots/cities")
            XCTAssertEqual(page.first { $0.fields.first == .init(key: "text", value: "yours-detail") }?.value("value"), "Home clocks, Work clocks")
        }
    }

    func testAServerKeptWithoutItsSchemeOpensItsSpots() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)
            let data = folder.appendingPathComponent("home/.config/openspot/data/remote-spots")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try "up.test\nhttps://up.test\n".write(to: data.appendingPathComponent("servers"), atomically: true, encoding: .utf8)

            let servers = try await Self.answer(remoteSpots, "show", "")
            let spots = try await Self.answer(remoteSpots, "show", "input.openspot.route=up.test\n")

            XCTAssertEqual(servers.items.map(\.title), ["up.test", "Add a server…"])
            XCTAssertEqual(servers.items.first?.fields.first { $0.key == "action" }?.value, "route push up.test")
            XCTAssertEqual(spots.items.map(\.title), ["Cities"])
        }
    }

    func testASpotPageAsksForItsSettingsAndCreateSetsThemOnTheNewRemoteSpot() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)

            let page = TextBlock.blocks(in: try await Self.text(remoteSpots, "show", "input.openspot.route=https://up.test/spots/weather\n"))
            _ = try await Self.text(remoteSpots, "create", "input.openspot.route=https://up.test/spots/weather\ninput.name=Weather\ninput.setting.city=Lisbon\n")

            XCTAssertEqual(page.compactMap { $0.value("field") }, ["name", "setting.city"])
            XCTAssertEqual(page.first { $0.value("field") == "setting.city" }?.value("value"), "Berlin")
            XCTAssertEqual(try self.read("set", in: folder), "setting set --spot home-clocks city Lisbon\n")
        }
    }

    func testRemovingAServerWaitsForUndoThenRemovesItAndEachRemoteSpotOfIt() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)
            let data = folder.appendingPathComponent("home/.config/openspot/data/remote-spots")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try "https://up.test/\nhttps://down.test\n".write(to: data.appendingPathComponent("servers"), atomically: true, encoding: .utf8)
            try "item=home-clocks\ntitle=Home clocks\nremote=https://up.test/spots/cities\n\nitem=far\ntitle=Far\nremote=https://down.test/spots/cities\n\nitem=links\ntitle=Links\n".write(to: folder.appendingPathComponent("mine"), atomically: true, encoding: .utf8)

            let servers = TextBlock.blocks(in: try await Self.text(remoteSpots, "show", ""))
            _ = try await Self.text(remoteSpots, "remove", "input.openspot.item=\(try XCTUnwrap(servers.first { $0.value("title") == "up.test" }?.value("item")))\n")
            let left = try await Self.answer(remoteSpots, "show", "")

            let remove = servers.first { $0.value("button") == "remove" }
            XCTAssertEqual(remove?.value("scope"), "item")
            XCTAssertEqual(remove?.value("shortcut"), "cmd+backspace")
            XCTAssertNotNil(remove?.value("confirm"))
            XCTAssertEqual(try self.read("removed", in: folder), "spot remove home-clocks\n")
            XCTAssertEqual(left.items.map(\.title), ["down.test", "Add a server…"])
            XCTAssertEqual(try self.read("servers", in: folder), "down.test\n")
            XCTAssertFalse(FileManager.default.fileExists(atPath: data.appendingPathComponent("servers").path))
        }
    }

    func testAServerThatStopsAnsweringSaysWhyOnItsRow() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)
            let data = folder.appendingPathComponent("home/.config/openspot/data/remote-spots")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try "https://down.test\n".write(to: data.appendingPathComponent("servers"), atomically: true, encoding: .utf8)

            let servers = try await Self.answer(remoteSpots, "show", "")

            XCTAssertEqual(servers.items.first?.title, "down.test")
            XCTAssertEqual(servers.items.first?.subtitle, "down.test cannot be reached: Could not connect to the server.")
        }
    }

    func testTheFirstPageBrowsesEachServerAtOnce() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)
            let data = folder.appendingPathComponent("home/.config/openspot/data/remote-spots")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try "one.test\ntwo.test\n".write(to: data.appendingPathComponent("servers"), atomically: true, encoding: .utf8)

            let servers = try await Self.answer(remoteSpots, "show", "")

            XCTAssertEqual(servers.items.map(\.title), ["one.test", "two.test", "Add a server…"])
            XCTAssertEqual(servers.items.prefix(2).map(\.subtitle), ["1 spot", "1 spot"])
        }
    }

    func testAServerThatCannotBeReachedSaysWhyInTheFormAndIsNotKept() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)

            let refused = try await Self.text(remoteSpots, "connect", "input.server=https://down.test\n")
            let listed = try await Self.answer(remoteSpots, "show", "")

            XCTAssertEqual(refused, "error=down.test cannot be reached: Could not connect to the server.\n")
            XCTAssertEqual(listed.items, [])
        }
    }

    func testWithNoServerTheFirstPageSaysHowRemoteSpotsWorkAndAddOpensTheForm() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)

            let empty = try await Self.answer(remoteSpots, "show", "")
            let opened = try await Self.text(remoteSpots, "add", "")

            XCTAssertEqual(empty.parts.first { $0.id == "add" }?.label, "Add a server")
            XCTAssertTrue(empty.parts.contains { $0.id == "guide.title" })
            XCTAssertEqual(opened, "")
            XCTAssertEqual(try self.read("routes", in: folder), "route push add\n")
        }
    }
    func testThePageOfASpotOnAServerNamesWhereItRunsAndOffersItsTitleAsTheName() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)

            let text = try await Self.text(remoteSpots, "show", "input.openspot.route=https://up.test/spots/cities\n")
            let blocks = TextBlock.blocks(in: text)

            XCTAssertEqual(blocks.first?.value("title"), "Cities")
            XCTAssertEqual(blocks.first { $0.fields.first == .init(key: "text", value: "about-detail") }?.value("value"), "Runs on up.test. Each word you give it, with what you type or pick, goes there.")
            XCTAssertEqual(blocks.first { $0.fields.first == .init(key: "field", value: "name") }?.value("value"), "Cities")
            XCTAssertNotNil(blocks.first { $0.fields.first == .init(key: "button", value: "create") })
        }
    }

    func testCreateMakesARemoteSpotUnderItsNameAndPutsItFirstOnThePanel() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)

            _ = try await Self.text(remoteSpots, "create", "input.name=Home clocks\ninput.openspot.route=https://up.test/spots/cities\n")

            XCTAssertEqual(try self.read("added", in: folder), "spot add https://up.test/spots/cities --name Home clocks --yes\n")
            XCTAssertEqual(try self.read("placed", in: folder), "panel top home-clocks --select\n")
            XCTAssertEqual(try self.read("routes", in: folder), "route close\n")
        }
    }

    func testAddingAServerAuthorizesAsYouOnlyWhenYouSwitchItOn() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)

            let form = TextBlock.blocks(in: try await Self.text(remoteSpots, "show", "input.openspot.route=add\n"))
            _ = try await Self.text(remoteSpots, "connect", "input.server=up.test\ninput.authorize=true\n")
            let authorized = try self.read("servers", in: folder)
            _ = try await Self.text(remoteSpots, "connect", "input.server=up.test\ninput.authorize=false\n")

            let authorize = form.first { $0.value("field") == "authorize" }
            XCTAssertEqual(authorize?.value("title"), "Authorize as you")
            XCTAssertEqual(authorize?.value("type"), "bool")
            XCTAssertEqual(authorize?.value("value"), "false")
            XCTAssertEqual(authorized, "up.test --authorize\n")
            XCTAssertEqual(try self.read("servers", in: folder), "up.test\n")
        }
    }

    func testAServerThatAnEarlierBuildKeptMovesToOpenspotOnce() async throws {
        try await withPrivateHome { folder in
            let remoteSpots = try self.remoteSpots(in: folder)
            let data = folder.appendingPathComponent("home/.config/openspot/data/remote-spots")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try "up.test\n".write(to: data.appendingPathComponent("servers"), atomically: true, encoding: .utf8)

            let servers = try await Self.answer(remoteSpots, "show", "")

            XCTAssertEqual(servers.items.map(\.title), ["up.test", "Add a server…"])
            XCTAssertEqual(try self.read("servers", in: folder), "up.test\n")
            XCTAssertFalse(FileManager.default.fileExists(atPath: data.appendingPathComponent("servers").path))
        }
    }
}
