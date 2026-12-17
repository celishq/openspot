import XCTest
@testable import OpenspotCore

final class WindowsSpotTests: RepoSpotsCase {
    private static let link = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"

    private static let program = Task { try await build() }
    private static let standInProgram = Task { try await build(standIns: standIns) }
    private static let moved = "-0.01 25 720 875"

    private static func build(standIns: [String: String] = [:]) async throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-windows-\(UUID().uuidString)/windows.spot", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.spot("windows"), to: folder)
        for (file, text) in standIns { try text.write(to: folder.appendingPathComponent("sources/\(file)"), atomically: true, encoding: .utf8) }
        guard let build = SpotBuild(folder: folder) else { throw SpotError.fault("Windows names no build.") }
        try await build.run()
        return build.program
    }

    private static let standIns = [
        "board.swift": """
        import Foundation
        let folder = ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? ""
        func note(_ word: String) {
            let file = folder + "/notes"
            let old = (try? String(contentsOfFile: file, encoding: .utf8)) ?? ""
            try? (old + word + "\\n").write(toFile: file, atomically: true, encoding: .utf8)
        }
        enum Choice {
            case place(CGRect)
            case save(Zone)
        }
        final class Board {
            static let columns = 6
            static let rows = 6
            private var picked: ((Choice?) -> Void)?
            func show(_ front: Front, for purpose: Purpose, picked: @escaping (Choice?) -> Void) {
                note("show")
                var zone: Zone?
                switch purpose {
                case .place(let before): if let before { note("before \\(before.words)") }
                case .choose(let chosen):
                    zone = chosen
                    note("zone \\(chosen.name) \\(chosen.area?.parts ?? "none")")
                }
                let third = Area(x: Span(start: 0, length: 1 / 4), y: .full)
                switch ProcessInfo.processInfo.environment["BOARD"] ?? "" {
                case "cancel": DispatchQueue.main.async { picked(nil) }
                case "left": DispatchQueue.main.async { picked(.place(CGRect(x: 0, y: 25, width: 720, height: 875))) }
                case "save": DispatchQueue.main.async { picked(.save(Zone(id: zone?.id, name: third.name, area: third))) }
                default: self.picked = picked
                }
            }
            func hide() {
                note("hide")
                let done = picked
                picked = nil
                done?(nil)
            }
            func land() { note("land") }
        }
        """, "front.swift": """
        import Foundation
        struct Front {
            let window: Held?
            let displays = [CGRect(x: 0, y: 25, width: 1440, height: 875)]
            static func read() -> Front {
                let text = (try? String(contentsOfFile: folder + "/frame", encoding: .utf8)) ?? "100 120 800 600"
                let side = text.split(separator: " ").compactMap { Double($0) }
                return Front(window: Held(id: "7-42", frame: CGRect(x: side[0], y: side[1], width: side[2], height: side[3])))
            }
        }
        """
    ]

    private func windows(in folder: URL, board: String = "", openspot: String = "echo \"$*\" >> '%@/calls'") async throws -> (ScriptProcess, SpotFrames) {
        try "#!/bin/sh\n[ \"$1\" = notify ] && { shift; echo \"$*\" >> '\(folder.path)/toasts'; exit 0; }\n\(openspot.replacingOccurrences(of: "%@", with: folder.path))\n".writeScript(to: folder.appendingPathComponent("tools/openspot"))
        try "#!/bin/sh\necho \"$*\" >> '\(folder.path)/opened'\n".writeScript(to: folder.appendingPathComponent("tools/open"))
        let script = staying(try await Self.standInProgram.value, as: "windows", home: folder, variables: ["BOARD": board, "OPENSPOT_DATA": folder.path])
        return (script, SpotFrames(script.start()))
    }

    private func press(_ keys: String..., window: String = "100 120 800 600", areas: String = "0 25 1440 875") async throws -> [String] {
        let windows = try await Self.program.value
        return try await ScriptProcess.output(url: windows, arguments: ["keys", window, areas] + keys, base: TestEnvironment.values).split(separator: "\n").map(String.init)
    }

    private func calls(in folder: URL) -> String {
        (try? read("calls", in: folder)) ?? ""
    }

    func testAnArrowTakesAHalfAndTheNextOneACorner() async throws {
        let pressed = try await press("left", "up", "right", "right", "down")

        XCTAssertEqual(pressed, [
            "-0.01 25 720 875|Left, 1/2 wide, full height",
            "-0.01 25 720 438|Top left, 1/2 wide, 1/2 high",
            "360 25 720 438|Top center, 1/2 wide, 1/2 high",
            "720 25 720 438|Top right, 1/2 wide, 1/2 high",
            "720 244 720 437|Middle right, 1/2 wide, 1/2 high"
        ])
    }

    func testASidewaysShiftArrowMovesTheFreeSideAndUpGrowsOnEachSide() async throws {
        let left = try await press("left", "shift+right", "shift+right", "shift+right", "shift+right", "shift+left")
        let right = try await press("right", "shift+left", "shift+right", "shift+right")
        let top = try await press("up", "shift+up", "shift+down", "shift+down")
        let bottom = try await press("down", "shift+up", "shift+down", "shift+down")
        let center = try await press("left", "right", "shift+right")
        let filled = try await press("right", "shift+left", "shift+left", "shift+left", "shift+left", "shift+right")

        XCTAssertEqual(left.map { $0.split(separator: "|")[1] }, [
            "Left, 1/2 wide, full height", "Left, 2/3 wide, full height", "Left, 3/4 wide, full height", "Full screen", "Full screen", "Left, 3/4 wide, full height"
        ])
        XCTAssertEqual(right.map { $0.split(separator: "|")[1] }, [
            "Right, 1/2 wide, full height", "Right, 2/3 wide, full height", "Right, 1/2 wide, full height", "Right, 1/3 wide, full height"
        ])
        XCTAssertEqual(top.map { $0.split(separator: "|")[1] }, [
            "Top, full width, 1/2 high", "Top, full width, 2/3 high", "Top, full width, 1/2 high", "Top, full width, 1/3 high"
        ])
        XCTAssertEqual(bottom.map { $0.split(separator: "|")[1] }, [
            "Bottom, full width, 1/2 high", "Bottom, full width, 2/3 high", "Bottom, full width, 1/2 high", "Bottom, full width, 1/3 high"
        ])
        XCTAssertEqual(filled.suffix(3).map { $0.split(separator: "|")[1] }, ["Full screen", "Full screen", "Right, 3/4 wide, full height"])
        XCTAssertEqual(center.last, "240 25 960 875|Center, 2/3 wide, full height")
    }

    func testAPointedDotTakesTheChosenSizeAroundItAndOneDotWithNoSize() async throws {
        let sized = try await press("left", "up", "3,3", "0,0", "5,5")
        let none = try await press("0,0")

        XCTAssertEqual(sized[2], "480 317 720 437|1/2 wide, 1/2 high")
        XCTAssertEqual(sized[3], "-0.01 25 720 438|Top left, 1/2 wide, 1/2 high")
        XCTAssertEqual(sized[4], "720 463 720 437|Bottom right, 1/2 wide, 1/2 high")
        XCTAssertEqual(none, ["-0.01 25 240 146|Top left, 1/6 wide, 1/6 high"])
    }

    func testAnOptionArrowMovesTheWindowAtItsOwnSize() async throws {
        let free = try await press("option+right", "option+right", "option+down")
        let chosen = try await press("left", "option+right")

        XCTAssertEqual(free, ["320 120 800 600|Center, same size", "640 120 800 600|Right, same size", "640 163 800 600|Middle right, same size"])
        XCTAssertEqual(chosen.last, "320 25 800 600|Top center, same size")
    }

    func testAnArrowPastTheEdgeGoesToTheDisplayBesideIt() async throws {
        let two = "0 25 1440 875;1440 0 1920 1080"
        let half = try await press("right", "right", "left", areas: two)
        let own = try await press("option+right", "option+right", "option+right", areas: two)
        let alone = try await press("right", "right")

        XCTAssertEqual(half, ["720 25 720 875|Right, 1/2 wide, full height", "1440 -0.01 960 1080|Left, 1/2 wide, full height", "720 25 720 875|Right, 1/2 wide, full height"])
        XCTAssertEqual(try XCTUnwrap(own.last).hasPrefix("1440 "), true)
        XCTAssertEqual(try XCTUnwrap(own.last).hasSuffix(" 800 600|Left, same size"), true, own.last ?? "")
        XCTAssertEqual(alone.last, alone.first)
    }

    func testADragTakesTheCellsBetweenTwoCornersAndTheKeysGoOnFromIt() async throws {
        let dragged = try await press("1,1-4,3", "4,3-1,1", "0,0-5,5", "-2,0-9,0", "2,0-4,5", "right")

        XCTAssertEqual(dragged[0], "240 171 960 437|Center, 2/3 wide, 1/2 high")
        XCTAssertEqual(dragged[1], dragged[0])
        XCTAssertEqual(dragged[2], "-0.01 25 1440 875|Full screen")
        XCTAssertEqual(dragged[4], "480 25 720 875|1/2 wide, full height")
        XCTAssertEqual(dragged[5], "720 25 720 875|Right, 1/2 wide, full height")
    }

    func testEachFrameOfTheBoardIsTheFrameThatTheMoveGivesTheWindow() async throws {
        for area in ["0 33 1728 1084", "-1920 -200 1920 1055", "0 0 2560 1415"] {
            for line in try await press("left", "up", "shift+right", "right", "2,1-4,3", window: "0 100 800 600", areas: area) {
                let words = String(line.split(separator: "|")[0])
                let frame = words.split(separator: " ").compactMap { Double($0) }
                let move = try XCTUnwrap(WindowMove(words: [words]))

                XCTAssertFalse(move.needsArea, words)
                XCTAssertEqual(move.target(window: .zero, area: .zero), CGRect(x: frame[0], y: frame[1], width: frame[2], height: frame[3]))
            }
        }
    }

    func testEachFirstZoneMovesTheFrontWindowToItsOneAreaWithNoBoardOnEachPress() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder)
        defer { script.stop() }

        let spot = try XCTUnwrap(try SpotsFolder(url: Repo.root.appendingPathComponent("store")).scan().spots.first { $0.id == "windows" })
        for (call, zone) in ["full", "center", "left", "right", "top", "bottom", "left"].enumerated() {
            let value = try XCTUnwrap(spot.action(zone).value)
            script.send(text: "call=\(call)\narg=\(zone)\ninput.openspot.value=\(value)\n\n")
            try await wait("the end of \(zone)") { frames.ends.count == call + 1 }
        }

        XCTAssertEqual(calls(in: folder), """
        window move 0 0 1 1
        window move 0.175 0.175 0.65 0.65
        window move 0 0 0.5 1
        window move 0.5 0 0.5 1
        window move 0 0 1 0.5
        window move 0 0.5 1 0.5
        window move 0 0 0.5 1

        """)
        XCTAssertFalse(notes(in: folder).contains("show"))
    }

    private static let sides = ["0 0 0.5 1", "0 0 0.3333333333333333 1", "0 0 0.3333333333333333 1", "0 0 0.25 1"]

    private func pressSides(_ call: Int, of script: ScriptProcess) {
        script.send(text: "call=\(call)\narg=left\n" + Self.sides.map { "input.openspot.value=\($0)\n" }.joined() + "\n")
    }

    private func moves(in folder: URL) -> [String] {
        calls(in: folder).split(separator: "\n").map { String($0.dropFirst("window move ".count)) }
    }

    func testEachPressOfASharedShortcutTakesTheZoneAfterTheOneTheWindowIsIn() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder)
        defer { script.stop() }

        for (call, frame) in ["100 120 800 600", "0 25 720 875", "0 25 480 875", "0 25 360 875", "300 200 500 400"].enumerated() {
            try frame.write(to: folder.appendingPathComponent("frame"), atomically: true, encoding: .utf8)
            pressSides(call, of: script)
            try await wait("the end of press \(call)") { frames.ends.count == call + 1 }
        }

        XCTAssertEqual(moves(in: folder), [Self.sides[0], Self.sides[1], Self.sides[3], Self.sides[0], Self.sides[0]])
    }

    func testAWindowThatCannotGetAsSmallAsItsZoneStillTakesTheNextOneAfterTheSpotStartsAgain() async throws {
        let folder = try temporaryFolder()
        let stuck = "echo \"$*\" >> '%@/calls'\nprintf '0 25 720 875' > '%@/frame'"
        for call in 0..<4 {
            let (script, frames) = try await windows(in: folder, openspot: stuck)
            pressSides(call, of: script)
            try await wait("the end of press \(call)") { frames.ends.count == 1 }
            script.stop()
        }

        XCTAssertEqual(moves(in: folder), [Self.sides[0], Self.sides[1], Self.sides[3], Self.sides[0]])
    }

    func testFastPressesTakeTheZonesOneAfterAnotherWhileTheWindowStillMoves() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder, openspot: "sleep 0.3\necho \"$*\" >> '%@/calls'")
        defer { script.stop() }

        for call in 0..<3 { pressSides(call, of: script) }
        try await wait("the end of each press") { frames.ends.count == 3 }

        XCTAssertEqual(moves(in: folder), [Self.sides[0], Self.sides[1], Self.sides[3]])
    }

    func testASavedZoneIsAnActionWithItsPictureThatMovesAWindowAndAsksForItsShortcut() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder, board: "save")
        defer { script.stop() }

        script.send(text: "call=1\narg=place\n\n")
        try await wait("the end of the save") { frames.ends == ["1"] }
        script.send(text: "call=2\narg=zone-left-1-4\ninput.openspot.value=0 0 0.25 1\n\n")
        try await wait("the end of the move") { frames.ends == ["1", "2"] }

        let icon = folder.appendingPathComponent("zone-0-0-250-1000.svg")
        XCTAssertEqual(calls(in: folder), """
        action list
        action add zone-left-1-4 --value 0 0 0.25 1 --icon \(icon.path) --title Left 1/4
        setting change key.zone-left-1-4
        window move 0 0 0.25 1

        """)
        XCTAssertTrue(try String(contentsOf: icon, encoding: .utf8).contains("<rect x=\"2.5\" y=\"4.5\" width=\"3.0\" height=\"8.0\""))
    }

    func testASecondZoneOfOneNameGetsItsOwnAction() async throws {
        let folder = try temporaryFolder()
        let list = "echo \"$*\" >> '%@/calls'\n[ \"$1 $2\" = 'action list' ] && printf 'item=left\\ntitle=Left\\n\\nitem=zone-left-1-4\\ntitle=Left 1/4\\n'\nexit 0"
        let (script, frames) = try await windows(in: folder, board: "save", openspot: list)
        defer { script.stop() }

        script.send(text: "call=1\narg=zone\n\n")
        try await wait("the end of the save") { frames.ends == ["1"] }

        XCTAssertTrue(calls(in: folder).contains("setting change key.zone-left-1-4-2\n"))
    }

    func testAZoneOpensTheBoardOnItsAreaAndTheSaveChangesOnlyItsAreaAndPicture() async throws {
        let folder = try temporaryFolder()
        let list = "echo \"$*\" >> '%@/calls'\n[ \"$1 $2\" = 'action list' ] && printf 'item=full\\ntitle=Full Screen\\n\\nitem=left\\ntitle=My Left\\nicon=x\\nvalue=0 0 0.5 1\\n'\nexit 0"
        let (script, frames) = try await windows(in: folder, board: "save", openspot: list)
        defer { script.stop() }

        script.send(text: "call=1\narg=zone\ninput.openspot.item=left\n\n")
        try await wait("the end of the save") { frames.ends == ["1"] }

        XCTAssertEqual(notes(in: folder), "show\nzone My Left 0 0 0.5 1\nland\n")
        XCTAssertEqual(calls(in: folder), """
        action list
        action add left --value 0 0 0.25 1 --icon \(folder.path)/zone-0-0-250-1000.svg

        """)
    }

    func testAReadOfTheSpotEndsWithNoWordAndNoMove() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder)
        defer { script.stop() }

        script.send(text: "call=1\narg=show\ninput.openspot.event=openspot.panel.open\n\n")
        try await wait("the end of the read") { frames.ends == ["1"] }

        XCTAssertEqual(toasts(in: folder), [])
        XCTAssertEqual(calls(in: folder), "")
    }

    func testAZoneWithNoAreaSaysWhereToChooseIt() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder)
        defer { script.stop() }

        script.send(text: "call=1\narg=zone-lost\n\n")
        try await wait("the end of the press") { frames.ends == ["1"] }

        XCTAssertEqual(toasts(in: folder), ["This zone has no area. Press its icon in the Settings of Windows."])
        XCTAssertEqual(calls(in: folder), "")
    }

    func testTheBoardGetsTheFrameTheWindowHadBeforeItsLastMove() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder, board: "cancel")
        defer { script.stop() }

        script.send(text: "call=1\narg=place\n\n")
        try await wait("the end of the first board") { frames.ends == ["1"] }
        XCTAssertEqual(notes(in: folder), "show\n")
        script.send(text: "call=2\narg=left\ninput.openspot.value=0 0 0.5 1\n\n")
        try await wait("the end of the move") { frames.ends == ["1", "2"] }
        script.send(text: "call=3\narg=place\n\n")
        try await wait("the end of the second board") { frames.ends == ["1", "2", "3"] }

        XCTAssertEqual(notes(in: folder), "show\nland\nshow\nbefore 100 120 800 600\n")
    }

    func testAPressHoldsItsCallUntilTheAreaIsAppliedAndMovesTheFrontWindowToIt() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder, board: "left")
        defer { script.stop() }

        script.send(text: "call=1\narg=place\n\n")
        try await wait("the end of the press") { frames.ends == ["1"] }

        XCTAssertEqual(calls(in: folder), "window move \(Self.moved)\n")
        XCTAssertEqual(notes(in: folder), "show\nland\n")
        XCTAssertEqual(toasts(in: folder), [])
    }

    func testAMoveWithoutAccessibilityOpensItsSettingsAndShowsNoFailure() async throws {
        let folder = try temporaryFolder()
        let refused = "echo link=\(Self.link)\necho 'Openspot cannot move the window.' >&2\nexit 1"
        let (script, frames) = try await windows(in: folder, board: "left", openspot: refused)
        defer { script.stop() }

        script.send(text: "call=1\narg=place\n\n")
        try await wait("the end of the press") { frames.ends == ["1"] }

        XCTAssertEqual(try read("opened", in: folder), "\(Self.link)\n")
        XCTAssertEqual(toasts(in: folder), [])
    }

    func testAMoveThatFailsForAnotherReasonSaysWhy() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder, board: "left", openspot: "echo 'Openspot cannot find a window to move.' >&2\nexit 1")
        defer { script.stop() }

        script.send(text: "call=1\narg=place\n\n")
        try await wait("the end of the press") { frames.ends == ["1"] }

        XCTAssertEqual(toasts(in: folder), ["Openspot cannot find a window to move."])
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("opened").path))
    }

    func testAPressThatThePersonCancelsMovesNothing() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder, board: "cancel")
        defer { script.stop() }

        script.send(text: "call=1\narg=place\n\n")
        try await wait("the end of the press") { frames.ends == ["1"] }

        XCTAssertEqual(calls(in: folder), "")
        XCTAssertEqual(notes(in: folder), "show\n")
    }

    func testASecondPressWhileThePanelShowsEndsAtOnceAndAStopHidesThePanel() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder)
        defer { script.stop() }

        script.send(text: "call=1\narg=place\n\ncall=2\narg=place\n\n")
        try await wait("the end of the second press") { frames.ends == ["2"] }
        XCTAssertEqual(notes(in: folder), "show\n")
        script.send(text: "stop=1\n\n")
        try await wait("the end of the first press") { frames.ends == ["2", "1"] }

        XCTAssertEqual(notes(in: folder), "show\nhide\n")
        XCTAssertEqual(calls(in: folder), "")
    }

    func testTheEndOfStdinEndsTheSpotWhileThePanelShows() async throws {
        let folder = try temporaryFolder()
        let (script, frames) = try await windows(in: folder)
        defer { script.stop() }

        script.send(text: "call=1\narg=place\n\n")
        try await wait("the panel") { self.notes(in: folder) == "show\n" }
        script.end()

        try await wait("the end of the spot") { !script.isRunning && frames.ended }
    }
}
