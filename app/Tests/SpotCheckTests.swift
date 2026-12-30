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
        try "#!/bin/sh\necho\n".writeScript(to: file, toml: "size = 'huge'")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings, [SpotCheck.Finding(spot: "weather", file: file.path, fault: "Weather has size = \"huge\". Write one of \(SpotSize.names).")])
        let json = try JSONSerialization.jsonObject(with: Data(SpotCheck.json(findings).utf8)) as? [[String: String]]
        XCTAssertEqual(json, [["spot": "weather", "file": file.path, "fault": "Weather has size = \"huge\". Write one of \(SpotSize.names)."]])
    }

    func testTheCheckSendsNoWordToTheServerOfARemoteSpot() async throws {
        let spot = folder.appendingPathComponent("far.spot", isDirectory: true)
        try FileManager.default.createDirectory(at: spot, withIntermediateDirectories: true)
        try "main = \"https://unanswered.invalid/spots/far\"\ntitle = \"Far\"\ndetail = \"Runs far away\"\nuses = { network = \"Runs on its server.\" }\n\n[on]\n\"openspot.panel.open\" = true\n".write(to: spot.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault), [])
    }

    func testACallWhoseUseTheSpotDoesNotListIsAFaultInShellAndInJavaScript() async throws {
        let shell = folder.appendingPathComponent("tea.spot/tea.sh")
        let script = folder.appendingPathComponent("mint.spot/mint.js")
        try "#!/bin/sh\nkept=$(openspot setting get --spot clipboard history)\nopenspot clipboard read\nopenspot setting get mine\necho item=a\necho title=A\n".writeScript(to: shell, toml: "main = 'tea.sh'\nuses = { clipboard-read = '' }")
        try "export default { async show(_, env) { await env.clipboard.read(); await env.setting.get(key); return 'item=a\\ntitle=A' } }\n".writeScript(to: script, toml: "main = 'mint.js'")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.filter { $0.fault.contains("calls") }, [
            SpotCheck.Finding(spot: "mint", file: script.path, fault: "Mint calls `openspot clipboard read`, which needs clipboard-read in the uses of its spot.toml. Add it there, or call no such command."),
            SpotCheck.Finding(spot: "tea", file: shell.path, fault: "Tea calls `openspot setting get`, which needs spots in the uses of its spot.toml. Add it there, or call no such command.")
        ])
    }

    func testACallThatTheSandboxOfTheSpotRefusesIsAFaultThatNamesWhatToCall() async throws {
        let shell = folder.appendingPathComponent("tea.spot/tea.sh")
        try "#!/bin/sh\nlsappinfo list >/dev/null\nprintf a | pbcopy\npbpaste\nprintf a | /usr/bin/pbcopy\necho item=a\necho title=A\n".writeScript(to: shell, toml: "main = 'tea.sh'")
        try "#!/bin/sh\nlsappinfo list >/dev/null\npbpaste | pbcopy\necho item=a\necho title=A\n".writeScript(to: folder.appendingPathComponent("mint.spot/mint.sh"), toml: "main = 'mint.sh'\nuses = { overlay = 'Shows a window.', clipboard-read = 'Reads it.' }")
        try "#!/bin/sh\n/usr/bin/true pbcopy\necho item=a\necho title=A\n".writeScript(to: folder.appendingPathComponent("rum.spot/rum.sh"), toml: "main = 'rum.sh'\nuses = { full-access = 'Copies.' }")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.filter { $0.fault.contains("sandbox") }, [
            SpotCheck.Finding(spot: "tea", file: shell.path, fault: "Tea calls lsappinfo, which its sandbox refuses. Call `openspot apps list` in its place."),
            SpotCheck.Finding(spot: "tea", file: shell.path, fault: "Tea calls /usr/bin/pbcopy, which its sandbox refuses. Call `pbcopy` in its place."),
            SpotCheck.Finding(spot: "tea", file: shell.path, fault: "Tea calls pbpaste, which its sandbox refuses. Add clipboard-read to its uses, or make no such call.")
        ])
    }

    func testEachSpotThatTakesAWayPastAShellScriptGetsANoteAndNoFault() async throws {
        try "#!/bin/sh\necho item=a\necho title=A\n".writeScript(to: folder.spotFile("clock"), toml: "main = 'clock.sh'")
        try "#!/bin/sh\necho item=a\necho title=A\n".writeScript(to: folder.spotFile("trend"), toml: "main = 'trend.sh'\nstay = true")
        try "export default { show() { return 'item=a\\ntitle=A' } }\n".writeScript(to: folder.appendingPathComponent("tip.spot/tip.js"), toml: "main = 'tip.js'")

        let check = SpotCheck(folder: SpotsFolder(url: folder))

        XCTAssertEqual(try check.notes(), [
            "tip: it takes JavaScript. Say in your answer why a shell script could not do it.",
            "trend: it takes stay = true. Say in your answer why a shell script could not do it."
        ])
    }

    func testASpotThatSendsAnAppleEventFromTheSandboxIsAFault() async throws {
        try "#!/bin/sh\nexit 0\nosascript -e 'tell application \"Music\" to playpause'\n".writeScript(to: folder.spotFile("music"), toml: "main = 'music.sh'")
        try "#!/bin/sh\nosascript -e 'return 2 + 2'\n".writeScript(to: folder.spotFile("sum"), toml: "main = 'sum.sh'")
        try "#!/bin/sh\nexit 0\nosascript -e 'tell application \"Music\" to playpause'\n".writeScript(to: folder.spotFile("player"), toml: "main = 'player.sh'\nuses = { full-access = '' }")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault).filter { $0.contains("sandbox") }, [
            "Music calls osascript, which its sandbox refuses. Add full-access to its uses, or make no such call."
        ])
    }

    func testAReadingSpotThatOpensALinkOrAnAppByItselfHearsHowToDoIt() {
        func faults(_ code: String) -> [String] { SandboxDoor.shut(for: [.calendar]).flatMap { $0.faults(in: code, for: [.calendar]) } }

        XCTAssertEqual(faults("/usr/bin/open \"$file\""), ["calls /usr/bin/open, which its sandbox refuses. Call `open` in its place."])
        for code in ["shortcuts view \"$name\"", "run(\"shortcuts\", [\"view\", name])"] {
            XCTAssertEqual(faults(code), ["calls shortcuts view, which its sandbox refuses. Add open to its uses, or make no such call."], code)
        }
        for code in ["#!/bin/sh\nopen \"https://a.com/$id\"\n", "a && open shortcuts://run"] {
            XCTAssertEqual(faults(code), ["calls open with a link, which its sandbox refuses. Add open to its uses, or make no such call."], code)
        }
        for code in ["#!/bin/sh\nopen \"$url\"\n", "open x-apple.systempreferences:com.apple.BluetoothSettings", "open class Panel {}", "shortcuts list", "is_open \"$1\""] {
            XCTAssertEqual(faults(code), [], code)
        }
        XCTAssertEqual(SandboxDoor.shut(for: [.calendar, .open]).flatMap { $0.faults(in: "shortcuts view a", for: [.calendar, .open]) }, [])
    }

    func testAProgramThatReachesTheNetworkWithoutTheUseIsAFault() {
        let code = "curl -s https://example.com | nc host 80\n"

        XCTAssertEqual(SandboxDoor.shut(for: []).flatMap { $0.faults(in: code, for: []) }, [
            "calls curl, which its sandbox refuses. Add network to its uses, or make no such call.",
            "calls nc, which its sandbox refuses. Add network to its uses, or make no such call."
        ])
        XCTAssertEqual(SandboxDoor.shut(for: [.network]).flatMap { $0.faults(in: code, for: [.network]) }, [])
    }

    func testASpotThatLoadsMoreRowsAndLeavesTheirSearchToOpenspotIsAFault() async throws {
        let program = "#!/bin/sh\necho item=a\necho title=A\n"
        try program.writeScript(to: folder.spotFile("orders"), toml: "main = 'orders.sh'\n[on]\n'openspot.sheet.more' = true")
        try program.writeScript(to: folder.spotFile("songs"), toml: "main = 'songs.sh'\n[on]\n'openspot.sheet.more' = true\n'openspot.sheet.text' = true")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings.map(\.fault), [
            "Orders loads more rows, so a search of those already loaded misses the rest. Add \"openspot.sheet.text\" = true to [on] of its spot.toml, and answer it with the rows that it finds."
        ])
    }

    func testAPlaceThatTheAuthorCannotChooseGetsANoteAndNoFault() async throws {
        try "#!/bin/sh\necho item=a\necho title=A\n".writeScript(to: folder.spotFile("tray"), toml: "main = 'tray.sh'\nplaces = ['card', 'menu']")
        let check = SpotCheck(folder: SpotsFolder(url: folder))

        let findings = await check.findings()

        XCTAssertEqual(findings, [])
        XCTAssertEqual(try check.notes(), [
            "tray: places takes \"card\", \"search\", \"attachment\" and \"menubar\", so Openspot leaves out \"menu\"."
        ])
    }

    func testTheTestsOfASpotAreNotCheckedAsASpot() async throws {
        try "#!/bin/sh\necho item=a\necho title=A\n".writeScript(to: folder.spotFile("notes"), toml: "")
        try "#!/bin/sh\nexit 1\n".writeScript(to: folder.appendingPathComponent("notes.spot/tests/run.sh"), toml: "size = 'huge'")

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

    func testAnOptionWithNoPictureIsAFaultThatNamesTheFile() async throws {
        try "#!/bin/sh\necho item=a\necho title=A\n".writeScript(to: folder.spotFile("notes"), toml: "[settings]\nlook = { type = 'choice', options = ['Paper', 'Ink'], pictures = 'looks' }")
        let looks = folder.spotFile("notes").deletingLastPathComponent().appendingPathComponent("looks", isDirectory: true)
        try FileManager.default.createDirectory(at: looks, withIntermediateDirectories: true)
        try Data([1]).write(to: looks.appendingPathComponent("Paper.jpg"))

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertEqual(findings, [SpotCheck.Finding(spot: "notes", file: looks.appendingPathComponent("Ink.jpg").path, fault: "Notes has no picture of Ink, an option of its setting look. Add looks/Ink.jpg")])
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

    func testTheLinkOfAnErrorIsAKeyThatACheckKnows() async throws {
        try "#!/bin/sh\nprintf 'error=Allow it.\\nlink=https://a.b\\n'\n".writeScript(to: folder.spotFile("fix"), toml: "")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings()

        XCTAssertFalse(findings.map(\.fault).contains { $0.contains("unknown key") }, "\(findings.map(\.fault))")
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
        for name in ["xcode-select", "nm", "xcrun"] { try "#!/bin/sh\nexit 0\n".writeScript(to: tools.appendingPathComponent(name)) }
        try "#!/bin/sh\nwhile [ $# -gt 0 ]; do [ \"$1\" = -o ] && printf built > \"$2\"; shift; done\n".writeScript(to: tools.appendingPathComponent("swiftc"))
        try "#!/bin/sh\nwhile [ $# -gt 0 ]; do [ \"$1\" = -output ] && printf both > \"$2\"; shift; done\n".writeScript(to: tools.appendingPathComponent("lipo"))
        let views = ViewLibrary(cache: folder.appendingPathComponent("cache"), tools: tools)

        let findings = await SpotCheck(folder: SpotsFolder(url: folder), views: views).findings()

        XCTAssertEqual(findings.map(\.fault), ["the view text.swift has the name of the kind text, so a text block never reaches it. Rename the file"])
    }
}
