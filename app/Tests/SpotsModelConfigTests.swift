import XCTest
@testable import OpenspotCore

@MainActor
final class SpotsModelConfigTests: PanelCase {
    private let disk = FakeDisk()

    override var configDisk: any ConfigDisk {
        disk
    }

    override func setUp() async throws {
        try await super.setUp()
        for name in ["a", "b", "c"] { try script(name, toml: "title = '\(name)'", ":") }
        await model.reload()
    }

    func testAnAllowedUseReachesTheLoadedSpot() async throws {
        let lock = model.files.lock
        try FileManager.default.createDirectory(at: lock.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try #"[{"source":"/x/a","paths":["a.spot"],"uses":[],"canDo":[]}]"#.write(to: lock.url, atomically: true, encoding: .utf8)
        takeCalls()
        let api = try XCTUnwrap(model.runs.api)
        let arguments = ["spot", "allow", "a", "clipboard"]
        let request = CommandRequest.test(arguments, in: model.files.environment)

        let answer = await api.work(for: request)?()

        XCTAssertEqual(answer?.code, 0, answer?.errors ?? "")
        XCTAssertEqual(model.runs.byID["a"]?.spot.uses, [.clipboard])
    }

    func testASpotThatShipsOffRunsNothingAndItsSettingsTurnItOn() async throws {
        try script("d", toml: "title = 'd'\nenabled = false", ":")
        try model.files.config.change { $0.assign(try XCTUnwrap(Trigger(text: "ctrl+option+d")), to: "d", act: .open) }
        await model.reload()
        takeCalls()
        let api = try XCTUnwrap(model.runs.api)

        XCTAssertNil(model.runs.byID["d"])
        XCTAssertFalse(model.entries.contains { $0.id == "d" })
        XCTAssertFalse(model.assignedKeys.all.contains { $0.spot == "d" })
        let rows = await api.work(for: CommandRequest.test(["setting", "list", "--spot", "d"], in: model.files.environment))?()
        XCTAssertTrue(rows?.output.contains("enabled") == true, rows?.output ?? "")

        let answer = await api.work(for: CommandRequest.test(["setting", "set", "--spot", "d", "enabled", "true"], in: model.files.environment))?()
        XCTAssertEqual(answer?.code, 0, answer?.errors ?? "")
        try await wait("the spot runs") { self.model.runs.byID["d"] != nil }
        XCTAssertTrue(model.entries.contains { $0.id == "d" })
    }

    func testTurningOnASpotGivesItTheFloatKeyItSuggestsWhenTheKeyIsFree() async throws {
        try script("d", toml: "title = 'd'\nenabled = false\nplaces = ['float']\n\n[settings]\nfloat = { default = 'option+cmd+v' }", ":")
        try script("e", toml: "title = 'e'\nenabled = false\nplaces = ['float']\n\n[settings]\nfloat = { default = 'option+cmd+e' }", ":")
        try model.files.config.change { $0.assign(try XCTUnwrap(Trigger(text: "option+cmd+e")), to: "a", act: .open) }
        await model.reload()
        takeCalls()
        let api = try XCTUnwrap(model.runs.api)

        _ = await api.work(for: CommandRequest.test(["setting", "set", "--spot", "d", "enabled", "true"], in: model.files.environment))?()
        _ = await api.work(for: CommandRequest.test(["setting", "set", "--spot", "e", "enabled", "true"], in: model.files.environment))?()

        let keys = model.files.config.read().keys
        XCTAssertEqual(keys.first { $0.spot == "d" && $0.act == .float }?.trigger.text, Trigger(text: "option+cmd+v")?.text)
        XCTAssertFalse(keys.contains { $0.spot == "e" })
    }

    func testTurningOnASpotOffersToTurnOnTheOneItNeeds() async throws {
        try script("d", toml: "title = 'Desk'\nenabled = false\n\n[bindings]\ntea = { spot = 'e' }", ":")
        try script("e", toml: "title = 'Tea'\nenabled = false", ":")
        await model.reload()
        takeCalls()
        let api = try XCTUnwrap(model.runs.api)

        _ = await api.work(for: CommandRequest.test(["setting", "set", "--spot", "d", "enabled", "true"], in: model.files.environment))?()
        XCTAssertTrue(host.toasts.last?.note.words.contains("Tea, which is off.") == true, "\(host.toasts)")
        XCTAssertNil(model.files.config.read().setting("enabled", of: "e"))
        model.run(try XCTUnwrap(host.toasts.last?.note.fix))

        try await wait("Tea runs") { self.model.runs.byID["e"] != nil }
        XCTAssertEqual(model.files.config.read().setting("enabled", of: "e"), "true")
    }

    func testASpotThatIsTurnedOffStopsRunning() async throws {
        takeCalls()
        let api = try XCTUnwrap(model.runs.api)

        let answer = await api.work(for: CommandRequest.test(["setting", "set", "--spot", "a", "enabled", "false"], in: model.files.environment))?()

        XCTAssertEqual(answer?.code, 0, answer?.errors ?? "")
        try await wait("the spot stops") { self.model.runs.byID["a"] == nil }
        XCTAssertNotNil(model.runs.byID["b"])
    }

    func testASectionThatAChangeDoesNotNameIsNotLost() async throws {
        try model.files.config.change { $0.set(columns: 6) }

        model.configChanged(.keys, to: model.files.config.readKept())
        await model.spotsChanged()

        XCTAssertEqual(model.panel, PanelLayout(columns: 6))
    }

    func testAChangeThatTheAPIHandsOverReadsNoConfigFromTheDisk() throws {
        let trigger = try XCTUnwrap(Trigger(text: "ctrl+option+l"))
        let next = try model.files.config.change { $0.assign(trigger, to: "a", act: .float) }
        let reads = disk.reads

        model.configChanged(.keys, to: next)
        model.configChanged(.value(spot: "a", caller: nil), to: next)
        model.configChanged(.spots(["a"]), to: next)

        XCTAssertEqual(disk.reads, reads)
        XCTAssertEqual(model.config, next.config)
    }

    func testAKeyOfTheAppAndAPanelBuildNoPanel() async throws {
        let builds = model.panelBuilds
        let key = try XCTUnwrap(Shortcut(text: "option+space"))

        model.configChanged(.keys, to: try model.files.config.change { $0.set(key, for: "panel-key") })
        model.set(columns: 6)
        await model.spotsChanged()

        XCTAssertEqual(model.panelBuilds, builds)
        XCTAssertEqual(model.panel, PanelLayout(columns: 6))
        XCTAssertEqual(model.config, Config(text: disk.text ?? ""))
    }

    func testAColumnSwitchWidensThePanelOnceAndLaysOutNoTheme() {
        model.openHub()
        let layOuts = host.layOuts.count

        model.set(columns: 8)

        XCTAssertEqual(host.layOuts.count, layOuts)
        XCTAssertEqual(host.widths, [PanelLayout(columns: 8).windowWidth])
    }

    func testAnEditKeyReadsNoConfigFromTheDisk() throws {
        model.hold([.command])
        model.point(at: .panel(CGPoint(x: model.placements[0].rect.midX, y: model.placements[0].rect.midY)))
        XCTAssertTrue(model.isQuickArranging)
        let reads = disk.reads
        var writes = disk.writes
        let wrote = { () -> Bool in
            defer { writes = self.disk.writes }
            return self.disk.writes == writes + 1
        }

        _ = model.handleKey(ActionKey(name: "right", isShift: true))
        XCTAssertTrue(wrote())
        _ = model.handleKey(ActionKey(name: "left", isShift: true))
        XCTAssertTrue(wrote())
        model.set(columns: 6)
        XCTAssertTrue(wrote())
        model.prefer(.large, for: "b")
        model.takeOffPanel("c")

        XCTAssertEqual(disk.reads, reads)
        XCTAssertEqual(host.notes, [])
        XCTAssertEqual(model.config, Config(text: disk.text ?? ""))
    }

    func testAFailedWriteLeavesThePanelAsItWasAndShowsAToast() throws {
        model.openHub()
        let order = model.visible.map(\.id)
        let config = model.config
        disk.fail(true)

        let placements = model.placements
        model.moveSpot(order[0], to: PanelCell(row: 3, column: 0))
        model.prefer(.large, for: order[0])
        model.set(columns: 6)

        XCTAssertEqual(model.visible.map(\.id), order)
        XCTAssertEqual(model.placements, placements)
        XCTAssertEqual(model.config, config)
        XCTAssertEqual(model.panel, PanelLayout())
        XCTAssertEqual(host.notes.count, 3)
        XCTAssertTrue(host.notes.allSatisfy { $0.hasPrefix("Openspot could not save the ") })
    }

    func testAChangeThatArrivesLateDoesNotPutBackAnOldConfig() throws {
        model.openHub()
        let trigger = try XCTUnwrap(Trigger(text: "ctrl+option+l"))
        let early = try model.files.config.change { $0.assign(trigger, to: "a", act: .float) }
        let first = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "x") }
        let second = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "y") }
        model.configChanged(.spots(["y"]), to: second)
        model.prefer(.small, for: "a")
        let config = model.config

        model.configChanged(.keys, to: early)
        model.configChanged(.spots(["x"]), to: first)

        XCTAssertEqual(model.config, config)
        XCTAssertEqual(model.visible.first { $0.id == "a" }?.size, .small)
        model.prefer(.small, for: "b")
        let written = Config(text: disk.text ?? "")
        XCTAssertEqual(written.arrangement.size(of: "a"), .small)
        XCTAssertEqual(written.arrangement.size(of: "b"), .small)
        XCTAssertEqual(written.arrangement.pinned, ["a", "b", "c", "x", "y"])
        XCTAssertEqual(written.keys.map(\.trigger), [trigger])
    }

    func testAnEditKeepsTheChangeOfAnotherCallerThatTheModelHasNotSeen() throws {
        model.openHub()
        try model.files.config.change { $0.arrangement.set(isInMenuBar: true, of: "z") }

        model.prefer(.small, for: "a")
        try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "y") }
        model.moveSpot("b", to: PanelCell(row: 5, column: 0))
        try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "w") }
        model.moveSpot("c", to: PanelCell(row: 6, column: 0))

        let written = Config(text: disk.text ?? "")
        XCTAssertEqual(written.arrangement.isOn(.menuBar, of: "z", over: SpotChoices()), true)
        XCTAssertEqual(written.arrangement.pinned, ["b", "y", "w", "a", "c"])
        XCTAssertEqual(written.arrangement.size(of: "a"), .small)
        XCTAssertEqual(written.arrangement.cells(of: "b"), [4: PanelCell(row: 5, column: 0)])
        XCTAssertEqual(written.arrangement.cells(of: "c"), [4: PanelCell(row: 6, column: 0)])
        XCTAssertEqual(host.notes, [])
    }
}
