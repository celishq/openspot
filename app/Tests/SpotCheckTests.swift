import XCTest
@testable import OpenspotCore

@MainActor
final class SpotCheckTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = try temporaryFolder()
    }

    func testAFindingNamesItsSpotItsFileAndItsFault() async throws {
        let file = folder.spotFile("weather")
        try "#!/bin/sh\necho\n".writeScript(to: file, toml: "state = 'huge'")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings, [SpotCheck.Finding(spot: "weather", file: file.path, fault: "Weather has an unknown state: huge. Use state = \"draft\" while it is built, or remove it.")])
        let json = try JSONSerialization.jsonObject(with: Data(SpotCheck.json(findings).utf8)) as? [[String: String]]
        XCTAssertEqual(json, [["spot": "weather", "file": file.path, "fault": "Weather has an unknown state: huge. Use state = \"draft\" while it is built, or remove it."]])
    }

    func testASpotThatServesAndStaysAliveAfterThePanelIsAwayIsAFault() async throws {
        let client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        var environment = TestEnvironment.values
        environment["PATH"] = client.deletingLastPathComponent().path + ":/usr/bin:/bin"
        let host = SpotRuns(environment: environment)
        _ = served(CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), app: FakeRunningApp(), runs: host))
        let spots = folder.appendingPathComponent("spots")
        let serve = ". \"$OPENSPOT_SH\"\nmain() { echo item=a; echo title=A; }\n"
        let idle = spots.appendingPathComponent("idle.spot/idle.sh")
        try "#!/bin/sh\n# It reads openspot.panel.away like any other word.\n\(serve)openspot_calls main \"$@\"\n".writeScript(to: idle, toml: "main = 'idle.sh'")
        try "#!/bin/sh\n\(serve)main() { [ \"$1\" = openspot.panel.away ] && exit 0; echo item=a; echo title=A; }\nopenspot_calls main \"$@\"\n".writeScript(to: spots.appendingPathComponent("leave.spot/leave.sh"), toml: "main = 'leave.sh'")
        try "#!/bin/sh\n# openspot_calls never runs here, and openspot.panel.away never comes.\necho item=a\necho title=A\n".writeScript(to: spots.appendingPathComponent("once.spot/once.sh"), toml: "main = 'once.sh'")
        defer { host.quit() }

        let findings = await SpotCheck(folder: SpotsFolder(url: spots), links: host.links, environment: environment).findings()

        XCTAssertEqual(findings.filter { $0.fault.contains("openspot.panel.away") }, [
            SpotCheck.Finding(spot: "idle", file: idle.path, fault: "Idle serves its calls but is still running after openspot.panel.away, so its process stays alive while nothing shows it. Exit on that word once it has no work left.")
        ])
    }

    func testTheIdleCheckEndsTheCallsCommandOfTheServerThoughItRunsInAGroupOfItsOwn() async throws {
        let client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        var environment = TestEnvironment.values
        environment["PATH"] = client.deletingLastPathComponent().path + ":/usr/bin:/bin"
        let host = SpotRuns(environment: environment)
        _ = served(CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), app: FakeRunningApp(), runs: host))
        defer { host.quit() }
        let spots = folder.appendingPathComponent("spots")
        let calls = folder.appendingPathComponent("calls").path
        try """
        #!/bin/sh
        printf 'item=a\\ntitle=A\\n'
        /usr/bin/perl -e 'setpgrp(0, 0); print STDERR "$$\\n"; exec @ARGV' openspot calls 2>> '\(calls)' | { IFS= read -r _; printf '\\n---\\nend=\\n---\\n'; /bin/cat >/dev/null; }
        """.writeScript(to: spots.appendingPathComponent("stay.spot/stay.sh"), toml: "main = 'stay.sh'")

        let findings = await SpotCheck(folder: SpotsFolder(url: spots), links: host.links, environment: environment).findings()

        XCTAssertEqual(findings.filter { $0.fault.contains("openspot.panel.away") }.map(\.spot), ["stay"])
        let pids = try String(contentsOfFile: calls, encoding: .utf8).split(separator: "\n").compactMap { Int32($0) }
        XCTAssertFalse(pids.isEmpty)
        try await wait("the end of each calls command") { pids.allSatisfy { kill($0, 0) != 0 } }
    }

    func testAServerThatAnswersACallWithNoTagOrNoEndIsAFaultInAnyLanguage() async throws {
        let client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        var environment = TestEnvironment.values
        environment["PATH"] = client.deletingLastPathComponent().path + ":/usr/bin:/bin"
        let host = SpotRuns(environment: environment)
        _ = served(CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), app: FakeRunningApp(), runs: host))
        let spots = folder.appendingPathComponent("spots")
        let serve = { (answer: String) in
            "#!/bin/sh\nprintf 'item=a\\ntitle=A\\n'\nopenspot calls </dev/null | {\n  read -r ready\n  printf '\\n---\\nend=0\\n---\\n'\n  while IFS= read -r line; do\n    case $line in\n      call=*) id=${line#call=} ;;\n      arg=openspot.panel.away) exit 0 ;;\n      '') [ -z \"$id\" ] || { \(answer); id=; } ;;\n    esac\n  done\n}\n"
        }
        let untagged = spots.appendingPathComponent("untagged.spot/untagged.sh")
        try serve("printf 'item=a\\ntitle=A\\n---\\nend=%s\\n---\\n' \"$id\"").writeScript(to: untagged, toml: "main = 'untagged.sh'\n[on]\nsearch = true")
        let endless = spots.appendingPathComponent("endless.spot/endless.sh")
        try serve("printf 'call=%s\\n\\nitem=a\\ntitle=A\\n---\\n' \"$id\"").writeScript(to: endless, toml: "main = 'endless.sh'\n[on]\nsearch = true")
        try serve("printf 'call=%s\\n\\nitem=a\\ntitle=A\\n\\nend=%s\\n---\\n' \"$id\" \"$id\"").writeScript(to: spots.appendingPathComponent("good.spot/good.sh"), toml: "main = 'good.sh'\n[on]\nsearch = true")
        defer { host.quit() }

        let findings = await SpotCheck(folder: SpotsFolder(url: spots), timeout: 2, links: host.links, environment: environment).findings()

        XCTAssertEqual(findings.filter { $0.fault.contains("call=<n>") }.sorted { ($0.spot ?? "") < ($1.spot ?? "") }, [
            SpotCheck.Finding(spot: "endless", file: endless.path, fault: "Endless serves its calls but answered a served search with a frame that doesn't start with call=<n>, or with no end=<n> in 2 seconds. Start each frame of a call with call=<n>, and end the call with end=<n>."),
            SpotCheck.Finding(spot: "untagged", file: untagged.path, fault: "Untagged serves its calls but answered a served search with a frame that doesn't start with call=<n>, or with no end=<n> in 2 seconds. Start each frame of a call with call=<n>, and end the call with end=<n>.")
        ])
    }

    func testASpotWithNoSheetIsCheckedByASearchAndStaysAliveAfterThePanelIsAway() async throws {
        let client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        var environment = TestEnvironment.values
        environment["PATH"] = client.deletingLastPathComponent().path + ":/usr/bin:/bin"
        let host = SpotRuns(environment: environment)
        _ = served(CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), app: FakeRunningApp(), runs: host))
        let spots = folder.appendingPathComponent("spots")
        let serve = ". \"$OPENSPOT_SH\"\n"
        let find = spots.appendingPathComponent("find.spot/find.sh")
        let search = "main = 'find.sh'\n[on]\nsearch = true\n[actions.go]\ntitle = 'Go'"
        try "#!/bin/sh\n\(serve)main() { echo item=a; echo title=A; }\nopenspot_calls main \"$@\"\n".writeScript(to: find, toml: search)
        try "#!/bin/sh\n\(serve)main() { [ \"$1\" = openspot.panel.away ] && exit 0; echo item=a; echo title=A; }\nopenspot_calls main \"$@\"\n".writeScript(to: spots.appendingPathComponent("seek.spot/find.sh"), toml: search)
        defer { host.quit() }

        let findings = await SpotCheck(folder: SpotsFolder(url: spots), links: host.links, environment: environment).findings()

        XCTAssertEqual(findings.filter { $0.fault.contains("openspot.panel.away") }, [
            SpotCheck.Finding(spot: "find", file: find.path, fault: "Find serves its calls but is still running after openspot.panel.away, so its process stays alive while nothing shows it. Exit on that word once it has no work left.")
        ])
    }

    func testASpotThatServesWithNoSheetAndNoWordThatOnlyReadsGetsANoteThatItsIdleCostIsUnchecked() async throws {
        try "#!/bin/sh\n. \"$OPENSPOT_SH\"\nmain() { :; }\nopenspot_calls main \"$@\"\n".writeScript(to: folder.appendingPathComponent("go.spot/go.sh"), toml: "main = 'go.sh'\n[actions.go]\ntitle = 'Go'")
        try "#!/bin/sh\n. \"$OPENSPOT_SH\"\nmain() { :; }\nopenspot_calls main \"$@\"\n".writeScript(to: folder.appendingPathComponent("find.spot/find.sh"), toml: "main = 'find.sh'\n[on]\nsearch = true")
        try "#!/bin/sh\nopen -g /\n".writeScript(to: folder.appendingPathComponent("once.spot/once.sh"), toml: "main = 'once.sh'\n[actions.go]\ntitle = 'Go'")

        let check = SpotCheck(folder: SpotsFolder(url: folder))

        XCTAssertEqual(try check.notes(), [
            "go: it serves its calls, but has no sheet and hears no word that only reads, so openspot check cannot see whether it exits on openspot.panel.away. Make sure it does."
        ])
    }

    func testACallWhoseUseTheSpotDoesNotListIsAFaultInShellAndInJavaScript() async throws {
        let shell = folder.appendingPathComponent("tea.spot/tea.sh")
        let script = folder.appendingPathComponent("mint.spot/mint.js")
        try "#!/bin/sh\nkept=$(openspot setting get --spot clipboard history)\nopenspot clipboard read\nopenspot setting get mine\necho item=a\necho title=A\n".writeScript(to: shell, toml: "main = 'tea.sh'\nuses = { clipboard = '' }")
        try "export default { show() { openspot.call([\"clipboard\", \"read\"]); openspot.call([\"setting\", \"get\", key]); return 'item=a\\ntitle=A' } }\n".writeScript(to: script, toml: "main = 'mint.js'")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.filter { $0.fault.contains("calls") }, [
            SpotCheck.Finding(spot: "mint", file: script.path, fault: "Mint calls `openspot clipboard read`, which needs clipboard in the uses of its spot.toml. Add it there, or call no such command."),
            SpotCheck.Finding(spot: "tea", file: shell.path, fault: "Tea calls `openspot setting get`, which needs spots in the uses of its spot.toml. Add it there, or call no such command.")
        ])
    }

    func testEachSpotThatTakesAWayPastAShellScriptGetsANoteAndNoFault() async throws {
        try "#!/bin/sh\necho item=a\necho title=A\n".writeScript(to: folder.spotFile("clock"), toml: "main = 'clock.sh'")
        try "export default { show() { return 'item=a\\ntitle=A' } }\n".writeScript(to: folder.appendingPathComponent("tip.spot/tip.js"), toml: "main = 'tip.js'")

        let check = SpotCheck(folder: SpotsFolder(url: folder))

        XCTAssertEqual(try check.notes(), [
            "tip: it takes JavaScript. Say in your answer why a shell script could not do it."
        ])
    }

    func testASpotThatSendsAnAppleEventFromTheSandboxGetsANote() async throws {
        try "#!/bin/sh\nosascript -e 'tell application \"Music\" to playpause'\n".writeScript(to: folder.spotFile("music"), toml: "main = 'music.sh'")
        try "#!/bin/sh\nosascript -e 'return 2 + 2'\n".writeScript(to: folder.spotFile("sum"), toml: "main = 'sum.sh'")
        try "#!/bin/sh\nosascript -e 'tell application \"Music\" to playpause'\n".writeScript(to: folder.spotFile("player"), toml: "main = 'player.sh'\nuses = { full-access = '' }")

        let check = SpotCheck(folder: SpotsFolder(url: folder))

        XCTAssertEqual(try check.notes(), [
            "music: it tells another app to act with osascript, which macOS refuses from the spot sandbox. Use an openspot command, such as browser or clipboard paste, or name full-access in its uses."
        ])
    }

    func testAPlaceThatTheAuthorCannotChooseGetsANoteAndNoFault() async throws {
        try "#!/bin/sh\necho item=a\necho title=A\n".writeScript(to: folder.spotFile("tray"), toml: "main = 'tray.sh'\nplaces = ['card', 'attachment']")
        let check = SpotCheck(folder: SpotsFolder(url: folder))

        let findings = await check.findings()

        XCTAssertEqual(findings, [])
        XCTAssertEqual(try check.notes(), [
            "tray: places takes \"card\", \"search\" and \"menubar\", so Openspot leaves out \"attachment\"."
        ])
    }

    func testTheTestsOfASpotAreNotCheckedAsASpot() async throws {
        try "#!/bin/sh\necho item=a\necho title=A\n".writeScript(to: folder.spotFile("notes"), toml: "")
        try "#!/bin/sh\nexit 1\n".writeScript(to: folder.appendingPathComponent("notes.spot/tests/run.sh"), toml: "state = 'huge'")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings, [])
    }

    func testAValueWithANewLinePrintedByHandIsAFaultThatNamesTheHelper() async throws {
        let file = folder.spotFile("notes")
        try "#!/bin/sh\nprintf 'item=a\\ntitle=one\\ntwo\\n\\nitem=b\\ntitle=B\\ntitle=C\\n'\n".writeScript(to: file, toml: "")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault), [
            "the block item=a has a line with no =, as a value with a new line prints. Print each value from data with openspot_kv, openspot_item or esc",
            "the block item=b has title twice, as a value with a new line prints. Print each value from data with openspot_kv, openspot_item or esc"
        ])
    }

    func testABackslashBeforeAnyLetterButNOrABackslashIsAFaultThatNamesTheHelper() async throws {
        let file = folder.spotFile("notes")
        try "#!/bin/sh\nprintf '%s\\n' 'item=a' 'title=C:\\temp' 'detail=one\\ntwo \\\\ three'\n".writeScript(to: file, toml: "")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault), [
            "the block item=a has \\t in title, which is no escape. Print each value from data with openspot_kv, openspot_item or esc"
        ])
    }

    func testACheckRunsTheShowOfASpotWithASheetAndNotOfASpotWithCommandsAndNoEvents() async throws {
        let notes = folder.spotFile("notes")
        try "#!/bin/sh\nprintf 'item=a\\ntitle=one\\ntwo\\n'\n".writeScript(to: notes, toml: "title = 'Notes'")
        try "#!/bin/sh\nprintf 'item=a\\ntitle=one\\ntwo\\n'\n".writeScript(to: folder.spotFile("move"), toml: "title = 'Move'\n\n[actions.left]\ntitle = 'Left'")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.spot), ["notes"])
    }

    func testAnItemOrAnActionCannotTakeTheNameOfAHandler() async throws {
        try "#!/bin/sh\nprintf 'item=search\\ntitle=Search\\n'\n".writeScript(to: folder.spotFile("bills"), toml: "title = 'Bills'")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("tabs"), toml: "title = 'Tabs'\n\n[actions.show]\ntitle = 'Show'")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map { "\($0.spot ?? ""): \($0.fault)" }.sorted(), [
            "bills: an item cannot be called search",
            "tabs: Tabs has [actions.show], which takes the name of a handler that its [on] calls. Give the action another ID"
        ])
    }

    func testAnEventThatNoBindingNamesIsAFaultThatNamesTheFix() async throws {
        try "#!/bin/sh\nprintf 'item=t\\ntitle=T\\n'\n".writeScript(to: folder.spotFile("song"), toml: "[on]\n\"music.track\" = true\n\"openspot.clipboard.change\" = true")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault), ["Song has [on] music.track, which names no binding music. Add it to [bindings], such as music = { spot = \"<id>\" }"])
    }

    func testNoFaultIsAnEmptyList() async throws {
        try "#!/bin/sh\necho\n".writeScript(to: folder.spotFile("hello"))

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(SpotCheck.json(findings), "[]\n")
    }

    func testAStoppedCheckRunsNoMoreReads() async throws {
        let started = folder.appendingPathComponent("started")
        let far = folder.appendingPathComponent("far")
        let body = "if [ -f '\(started.path)' ]; then touch '\(far.path)'; fi; touch '\(started.path)'; sleep 30"
        try "#!/bin/sh\n\(body)\n".writeScript(to: folder.spotFile("first"), toml: "")
        try "#!/bin/sh\n\(body)\n".writeScript(to: folder.spotFile("second"), toml: "")
        let check = Task { await SpotCheck(folder: SpotsFolder(url: folder), timeout: 60).findings() }
        try await wait("the first read") { FileManager.default.fileExists(atPath: started.path) }

        check.cancel()
        _ = await check.value

        XCTAssertFalse(FileManager.default.fileExists(atPath: far.path))
    }

    func testAWordThatAPressRunsAndTheSpotDoesNotDeclareIsAFault() async throws {
        let file = folder.spotFile("notes")
        let view = "frame=\\n\\nbutton=save\\ntitle=Save\\n\\nbutton=go\\ntitle=Go\\naction=share\\n\\nfield=find\\naction=look\\n\\nfield=name\\n\\nitem=a\\naction=open\\n\\nitem=b\\naction=route push b\\n\\nitem=c\\n"
        try "#!/bin/sh\nprintf '\(view)'\n".writeScript(to: file, toml: "[actions.save]\n[actions.look]\n\(TestSpot.sheet)")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault), [
            "the button go runs share, which notes does not declare. Add [actions.share] to its spot.toml",
            "the field name runs name, which notes does not declare. Add [actions.name] to its spot.toml",
            "the item a runs open, which notes does not declare. Add [actions.open] to its spot.toml",
        ])
    }

    func testTheWordOfAViewThatSendsIsAFaultUntilTheSpotDeclaresIt() async throws {
        let file = folder.spotFile("cups")
        try "#!/bin/sh\nprintf 'frame=\\n\\nchart=week\\nvalue=3\\n\\npie=share\\nvalue=1\\n'\n".writeScript(to: file, toml: "views = ['chart.swift', 'pie.swift']\n\(TestSpot.sheet)")
        let view = { (body: String) in "import SwiftUI\n\nstruct SpotView: View {\n    let spot: SpotInput\n\n    var body: some View {\n        \(body)\n    }\n}\n" }
        try view(#"Button("Pick") { spot.send("1") }"#).write(to: file.deletingLastPathComponent().appendingPathComponent("chart.swift"), atomically: true, encoding: .utf8)
        try view(#"Text(spot["value"] ?? "")"#).write(to: file.deletingLastPathComponent().appendingPathComponent("pie.swift"), atomically: true, encoding: .utf8)

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault), ["the chart week runs week, which cups does not declare. Add [actions.week] to its spot.toml"])
    }

    func testAnEffectInTheRootIsAnUnknownKeyThatACheckReports() async throws {
        let root = "frame=\\ntoast=Saved\\nlink=https://a.b\\nselect=r\\npush=a\\npush.title=A\\npush.spot=b\\npush.replace=true\\npop=true\\n"
        try "#!/bin/sh\nprintf '\(root)\\nitem=r\\n'\n".writeScript(to: folder.spotFile("old"), toml: "")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault), ["toast", "link", "select", "push", "push.title", "push.spot", "push.replace", "pop"].map { "the root has an unknown key: \($0)" })
    }

    func testABlockThatStartsWithAnEffectIsAnItemThatACheckCannotRead() async throws {
        try "#!/bin/sh\nprintf 'toast=Saved\\n\\npop=true\\n\\nitem=r\\n'\n".writeScript(to: folder.spotFile("old"), toml: "")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault), ["cannot read the item toast=Saved", "cannot read the item pop=true"])
    }

    func testAViewNamedLikeAKindOfBlockIsReported() async throws {
        let file = folder.spotFile("meter")
        try "#!/bin/sh\n".writeScript(to: file, toml: "views = ['text.swift', 'dial.swift']")
        for name in ["text.swift", "dial.swift"] {
            try Data("struct SpotView {}\n".utf8).write(to: file.deletingLastPathComponent().appendingPathComponent(name))
        }
        let tools = folder.appendingPathComponent("tools")
        try "#!/bin/sh\nexit 0\n".writeScript(to: tools.appendingPathComponent("xcode-select"))
        try "#!/bin/sh\nwhile [ $# -gt 0 ]; do [ \"$1\" = -o ] && printf built > \"$2\"; shift; done\n".writeScript(to: tools.appendingPathComponent("swiftc"))
        try "#!/bin/sh\nwhile [ $# -gt 0 ]; do [ \"$1\" = -output ] && printf both > \"$2\"; shift; done\n".writeScript(to: tools.appendingPathComponent("lipo"))
        let views = ViewLibrary(cache: folder.appendingPathComponent("cache"), tools: tools)

        let findings = await SpotCheck(folder: SpotsFolder(url: folder), views: views).findings()

        XCTAssertEqual(findings.map(\.fault), ["the view text.swift has the name of the kind text, so a text block never reaches it. Rename the file"])
    }
}
