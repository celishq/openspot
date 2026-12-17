import XCTest
@testable import OpenspotCore

final class NewSpotTests: BuiltInCase {
    private var effects: (() -> [String])!
    private var repo: URL {
        repoSpots.deletingLastPathComponent()
    }

    override func setUp() async throws {
        try await super.setUp()
        try "# How Openspot works\n\nStart with your first spot.\n".write(to: guide, atomically: true, encoding: .utf8)
        try fake("pbcopy", "cat > '\(root.path)/direct'")
        let real = tools.appendingPathComponent("openspot-real")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: real)
        try fake("openspot", "[ \"$1 $2\" = 'clipboard copy' ] && exec cat > '\(root.path)/clipboard'\nexec '\(real.path)' \"$@\"")
        try fake("open", "echo \"$@\" > '\(root.path)/opened'")
        try fake("claude", "exit 0")
        try fake("mdfind", "exit 0")
        try await lookForAgents()
        effects = try recordEffects()
    }

    private func newSpot() throws -> Spot {
        try spot("new")
    }

    private func saved(_ name: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(name), encoding: .utf8)
    }

    func testItIsAListThatOpensWithCommandN() throws {
        let spot = try newSpot()
        let defaults = Config(text: try String(contentsOf: repo.appendingPathComponent("app/defaults.toml"), encoding: .utf8))

        XCTAssertEqual(spot.name, "New spot")
        XCTAssertEqual(spot.kind, .list)
        XCTAssertTrue(spot.isOnPanel)
        XCTAssertEqual(SpotChoices().spot(openedBy: ActionKey(name: "n", isCommand: true), over: defaults.arrangement), spot.id)
    }

    func testTheSheetIsOnlyAFieldToDescribeTheSpotThenTheAgentWhereItWorksCopyPromptAndMake() async throws {
        let output = try await newSpot().items(timeout: 60)

        XCTAssertEqual(output.parts.map(\.id), ["describe", "agent", "place", "make-0", "copy"])
        XCTAssertNotNil(output.tree.height(in: SpotTokens.partsWidth), "the sheet takes the height of its form")
        XCTAssertEqual(output.items, [])
        let field = try XCTUnwrap(output.parts.first)
        XCTAssertEqual(output.fields.first?.block.value("variant"), "multiline")
        XCTAssertEqual(field.control, .text("", placeholder: "Describe what you want to build", isReadOnly: false))
        let copy = try XCTUnwrap(output.parts.first { $0.id == "copy" })
        XCTAssertEqual(copy.title, "Copy prompt")
        XCTAssertEqual(copy.key, ActionKey(name: "return", isCommand: true, isShift: true))
        let make = try XCTUnwrap(output.parts.first { $0.id == "make-0" })
        XCTAssertEqual(make.title, "Build")
        XCTAssertEqual(make.after, .stay)
        XCTAssertEqual(output.tree.look(of: make.id), .strong)
        XCTAssertEqual(make.key, ActionKey(name: "return", isCommand: true))
        XCTAssertEqual(output.actions.map(\.title), ["Clear", "Read the guide", "Builds", "Open spots folder"])
    }

    func testAnAgentWhoseAppHasAnotherNameAndShipsItsCommandInsideWorksInOpenspotAndInItsApp() async throws {
        let app = try fakeApp("ChatGPT", id: "com.openai.codex")
        try "#!/bin/sh\nexit 0\n".writeScript(to: app.appendingPathComponent("Contents/Resources/codex-cli/bin/codex"))
        try fake("mdfind", "echo '\(app.path)'")
        try fake("defaults", "echo Dark")
        try await lookForAgents()

        let output = try await newSpot().answer("describe", input: "setting.agent=codex\n", timeout: 60)

        XCTAssertEqual(options(of: "agent", in: output.parts).map(\.title), ["Claude Code", "Codex"])
        XCTAssertEqual(options(of: "agent", in: output.parts).map { $0.icon?.image.map { URL(fileURLWithPath: $0).pathComponents.suffix(2).joined(separator: "/") } }, ["dark/claude.png", "dark/codex.png"])
        let places = options(of: "place", in: output.parts)
        XCTAssertEqual(places.first?.title, "Openspot")
        XCTAssertEqual(places.first { $0.id == "app-codex" }?.title, "ChatGPT", "\(places)")
        XCTAssertEqual(places.first { $0.id == "app-codex" }?.icon, .file(app.path))
    }

    func testAnEditorWithClaudeCodeIsAnAppThatTheNextOpenFindsWhileTheSheetShowsTheKeptList() async throws {
        let home = root.appendingPathComponent("home")
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".vscode/extensions/anthropic.claude-code-2.1.0"), withIntermediateDirectories: true)
        let app = try fakeApp("Visual Studio Code", id: "com.microsoft.VSCode")
        try fake("mdfind", "echo '\(app.path)'")

        try await TestEnvironment.with(["HOME": home.path]) {
            let runs = SpotRuns(environment: TestEnvironment.values)
            defer { runs.quit() }
            runs.panelOpened()
            let run = runs.run(for: try newSpot())
            run.open {}
            let places = { self.options(of: "place", in: run.panel?.parts ?? []).map(\.title) }

            try await wait("the kept list") { !places().isEmpty }
            XCTAssertFalse(places().contains("VS Code"))
            try await wait("VS Code among the apps") { places().last == "VS Code" }
            XCTAssertEqual(run.panel?.parts.first { $0.id == "place" }?.title, "App")
        }
    }

    func testBuildInTheClaudeAppOpensANewSessionWithThePromptAndNoFolderAndLeavesTheClipboard() async throws {
        let app = try fakeApp("Claude", id: "com.anthropic.claudefordesktop")
        try fake("mdfind", "echo '\(app.path)'")
        let real = tools.appendingPathComponent("openspot-real")
        try fake("openspot", """
        case "$1 $2" in
          'clipboard '*) echo "$@" >> '\(root.path)/clipboard' ;;
          *) exec '\(real.path)' "$@" ;;
        esac
        """)
        try await lookForAgents()
        let places = options(of: "place", in: try await newSpot().answer("describe", timeout: 60).parts).map(\.id)
        XCTAssertEqual(Array(places.prefix(2)), ["openspot", "app-claude"])
        let rest = places.dropFirst(2)
        XCTAssertFalse(zip(rest, rest.dropFirst()).contains { !$0.hasPrefix("term-") && $1.hasPrefix("term-") }, "\(places)")

        let output = try await newSpot().answer("make", input: "input.describe=A timer\nsetting.place=app-claude\n", timeout: 60)

        XCTAssertTrue(output.errors.isEmpty, "\(output.errors)")
        let opened = try XCTUnwrap(URLComponents(string: try saved("opened").trimmingCharacters(in: .whitespacesAndNewlines)))
        XCTAssertEqual(opened.scheme, "claude")
        XCTAssertEqual(opened.path, "/new")
        XCTAssertNil(opened.queryItems?.first { $0.name == "folder" })
        XCTAssertEqual(opened.queryItems?.first { $0.name == "q" }?.value?.contains("<request>\nA timer\n</request>"), true, "\(opened)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("clipboard").path))
    }

    func testABuildInATerminalWorksUntilItsSessionEndsAndThenIsReady() async throws {
        try fake("open", "[ \"$1\" = -a ] && sh \"$3\" > /dev/null 2>&1\nexit 0")
        try fake("claude", """
        grep -rh . "$OPENSPOT_DATA/builds"/*/step > '\(root.path)/step'
        printf '#!/bin/sh\\necho hi\\n' > "$PWD/log-run-distance.spot/log-run-distance.sh"
        chmod +x "$PWD/log-run-distance.spot/log-run-distance.sh"
        """)
        try forgetWays()

        let output = try await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=claude\nsetting.place=term-terminal\n", timeout: 60)

        XCTAssertTrue(output.errors.isEmpty, "\(output.errors)")
        XCTAssertEqual(try saved("step"), "Working in Terminal\n")
        let toml = try String(contentsOf: spots.appendingPathComponent("log-run-distance.spot/spot.toml"), encoding: .utf8)
        XCTAssertFalse(toml.contains("state"), toml)
        let paths = FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? []
        let state = try XCTUnwrap(paths.first { $0.contains("/builds/b") && $0.hasSuffix("/state") })
        XCTAssertEqual(try saved(state), "ready")
    }

    func testABuildInRexRunsTheAgentInANewRexWindowInTheSpotsFolder() async throws {
        let home = root.appendingPathComponent("home")
        try FileManager.default.createDirectory(at: home.appendingPathComponent("Applications/Rex.app"), withIntermediateDirectories: true)
        try fake("rex", "echo \"$@\" > '\(root.path)/rex'\n[ \"$1\" = run ] && eval \"cmd=\\${$#}\" && sh \"$cmd\" > /dev/null 2>&1\nexit 0")
        try fake("claude", """
        grep -rh . "$OPENSPOT_DATA/builds"/*/step > '\(root.path)/step'
        printf '#!/bin/sh\\necho hi\\n' > "$PWD/log-run-distance.spot/log-run-distance.sh"
        chmod +x "$PWD/log-run-distance.spot/log-run-distance.sh"
        """)
        try await lookForAgents()

        let places = options(of: "place", in: try await newSpot().answer("describe", timeout: 60).parts)
        XCTAssertEqual(places.first { $0.id == "term-rex" }?.title, "Rex", "\(places)")

        let output = try await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=claude\nsetting.place=term-rex\n", timeout: 60)

        XCTAssertTrue(output.errors.isEmpty, "\(output.errors)")
        XCTAssertEqual(try saved("step"), "Working in Rex\n")
        let args = try saved("rex")
        XCTAssertTrue(args.hasPrefix("run --cwd \(spots.path) -- "), args)
        XCTAssertTrue(args.hasSuffix(".command\n"), args)
    }

    func testBuildInAnAppHidesThePanelAndBuildInOpenspotKeepsIt() async throws {
        let app = try fakeApp("Claude", id: "com.anthropic.claudefordesktop")
        try fake("mdfind", "echo '\(app.path)'")
        try await lookForAgents()
        let build = { (place: String) in try await self.newSpot().answer("describe", input: "setting.place=\(place)\n", timeout: 60).parts.first { $0.id.hasPrefix("make-") } }

        let inApp = try await build("app-claude")
        let here = try await build("openspot")

        XCTAssertEqual(inApp?.after, .close)
        XCTAssertEqual(here?.after, .stay)
    }

    func testBuildInChatGPTOpensANewCodexThreadWithThePromptAndNoFolder() async throws {
        let app = try fakeApp("ChatGPT", id: "com.openai.codex")
        try "#!/bin/sh\nexit 0\n".writeScript(to: app.appendingPathComponent("Contents/Resources/codex-cli/bin/codex"))
        try fake("mdfind", "echo '\(app.path)'")
        try forgetWays()

        let output = try await newSpot().answer("make", input: "input.describe=A timer\nsetting.agent=codex\nsetting.place=app-codex\n", timeout: 60)

        XCTAssertTrue(output.errors.isEmpty, "\(output.errors)")
        let opened = try XCTUnwrap(URLComponents(string: try saved("opened").trimmingCharacters(in: .whitespacesAndNewlines)))
        XCTAssertEqual(opened.scheme, "codex")
        XCTAssertEqual(opened.host, "new")
        XCTAssertNil(opened.queryItems?.first { $0.name == "path" })
        XCTAssertEqual(opened.queryItems?.first { $0.name == "prompt" }?.value?.contains("<request>\nA timer\n</request>"), true, "\(opened)")
    }

    func testABuildInOpenspotStartsItsSpotAsADraft() async throws {
        try fake("claude", "cat \"$PWD/log-run-distance.spot/spot.toml\" > '\(root.path)/seen'")
        try forgetWays()

        var failure = ""
        do { _ = try await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=claude\nsetting.place=openspot\n", timeout: 60) } catch { failure = "\(error)" }

        let seen = try XCTUnwrap(try? saved("seen"), failure)
        XCTAssertTrue(seen.contains("state = \"draft\""), seen)
    }

    func testADoneBuildTakesTheDraftOffItsSpotPushesItToTheTopOfThePanelAndAQuickBuildShowsNoToast() async throws {
        try fake("claude", """
        printf '#!/bin/sh\\necho hi\\n' > "$PWD/log-run-distance.spot/log-run-distance.sh"
        chmod +x "$PWD/log-run-distance.spot/log-run-distance.sh"
        echo Done
        """)
        let real = tools.appendingPathComponent("openspot-real")
        try fake("openspot", """
        echo "$@" >> '\(root.path)/calls'
        case "$1 $2" in
          'panel top' | 'notify '*) exit 0 ;;
        esac
        exec '\(real.path)' "$@"
        """)
        try forgetWays()

        _ = try? await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=claude\nsetting.place=openspot\n", timeout: 60)

        let toml = try String(contentsOf: spots.appendingPathComponent("log-run-distance.spot/spot.toml"), encoding: .utf8)
        XCTAssertFalse(toml.contains("state"), toml)
        let calls = try saved("calls")
        XCTAssertTrue(calls.contains("panel top log-run-distance"), calls)
        XCTAssertFalse(calls.contains("notify --id build-"), calls)
        XCTAssertTrue(calls.contains("notify --remove build-"), calls)
    }

    func testBuildingAgainFromAFailedNewBuildNamesTheSameFolder() async throws {
        try fake("claude", "cat > '\(root.path)/asked'")
        try forgetWays()
        let settings = "setting.agent=claude\nsetting.place=openspot\n"
        _ = try? await newSpot().answer("make", input: "input.describe=Log my run distance\n" + settings, timeout: 60)
        let paths = FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? []
        let builds = root.appendingPathComponent(try XCTUnwrap(paths.first { $0.hasSuffix("/builds") }))
        let job = try XCTUnwrap(try FileManager.default.contentsOfDirectory(atPath: builds.path).first)

        _ = try? await newSpot().answer("make", input: "input.openspot.route=build/\(job)\ninput.describe=Try again\n" + settings, timeout: 60)

        let asked = try saved("asked")
        XCTAssertTrue(asked.contains("<request>\nTry again\n</request>"), asked)
        XCTAssertTrue(asked.contains("Build the spot in the folder \(spots.path)/log-run-distance.spot."), asked)
    }

    func testTheFolderOfANewSpotIsNamedByTheLatinWordsOfItsNameOrElseSpot() async throws {
        try fake("claude", "cat > '\(root.path)/asked'")
        try forgetWays()
        let settings = "setting.agent=claude\nsetting.place=openspot\n"

        _ = try? await newSpot().answer("make", input: "input.describe=Кава timer\n" + settings, timeout: 60)
        let mixed = try saved("asked")
        _ = try? await newSpot().answer("make", input: "input.describe=Кава тиждень\n" + settings, timeout: 60)
        let cyrillic = try saved("asked")

        XCTAssertTrue(mixed.contains("Build the spot in the folder \(spots.path)/timer.spot."), mixed)
        XCTAssertTrue(cyrillic.contains("Build the spot in the folder \(spots.path)/spot.spot."), cyrillic)
    }

    private func stepOfAnAgent(_ name: String, printing line: String, until words: String) async throws -> (step: String, asked: String) {
        try fake(name, """
        cat > '\(root.path)/asked'
        printf '%s\\n' '\(line)'
        tries=0
        until grep -rqs '\(words)' "$OPENSPOT_DATA/builds"; do
          [ $tries -lt 300 ] || exit 1
          sleep 0.1
          tries=$((tries + 1))
        done
        """)
        try forgetWays()
        _ = try? await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=\(name)\nsetting.place=openspot\n", timeout: 60)
        let paths = FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? []
        let step = try XCTUnwrap(paths.first { $0.contains("/builds/b") && $0.hasSuffix("/step") })
        return (try saved(step), try saved("asked"))
    }

    func testTheStepOfAClaudeBuildIsTheLastActionInItsStreamAndThePromptAsksForNoReport() async throws {
        let line = #"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Write","input":{"file_path":"/s/log.spot/view.html","content":"x"}}]}}"#

        let seen = try await stepOfAnAgent("claude", printing: line, until: "Writing view.html")

        XCTAssertEqual(seen.step, "Writing view.html")
        XCTAssertFalse(seen.asked.contains("openspot/new step"), seen.asked)
    }

    func testTheStepOfACodexBuildNamesTheOpenspotCommandItRuns() async throws {
        let line = #"{"type":"item.started","item":{"type":"command_execution","command":"bash -lc \"/x/openspot\" check spots ."}}"#

        let seen = try await stepOfAnAgent("codex", printing: line, until: "Checking the spot")

        XCTAssertEqual(seen.step, "Checking the spot")
    }

    func testAFailedClaudeBuildShowsTheErrorOfItsStream() async throws {
        try fake("claude", #"echo '{"type":"result","subtype":"error_during_execution","is_error":true,"result":"Credit balance is too low"}'; exit 1"#)
        try forgetWays()

        _ = try? await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=claude\nsetting.place=openspot\n", timeout: 60)

        let paths = FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? []
        let said = try XCTUnwrap(paths.first { $0.hasSuffix("/said") })
        XCTAssertEqual(try saved(said), "Credit balance is too low")
    }

    func testAFailedAgentShowsItsLastLine() async throws {
        try fake("claude", "echo 'Starting'\necho 'Not signed in. Run claude auth login.' >&2\nexit 1")
        try forgetWays()

        let failed = try? await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=claude\nsetting.place=openspot\n", timeout: 60)

        XCTAssertNil(failed)
        let paths = FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? []
        let said = try XCTUnwrap(paths.first { $0.hasSuffix("/said") })
        XCTAssertEqual(try saved(said), "Not signed in. Run claude auth login.")
    }

    func testABuildWithCodexGivesItThePromptOnStdinAndASandboxThatReachesOpenspot() async throws {
        try fake("codex", "echo \"$@\" > '\(root.path)/args'\ncat > '\(root.path)/asked'")
        try forgetWays()

        _ = try? await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=codex\nsetting.place=openspot\n", timeout: 60)

        let args = try saved("args")
        XCTAssertTrue(args.hasPrefix("exec --json --skip-git-repo-check -s workspace-write -c sandbox_workspace_write.network_access=true"), args)
        XCTAssertTrue(try saved("asked").contains("<request>\nLog my run distance\n</request>"))
    }

    func testAnAliasOfTheShellThatRunsClaudeIsAnAgentOfItsOwn() async throws {
        let alias = "alias claude-personal='OPENSPOT_ACCOUNT=personal claude'\n"
        for rc in [".zshrc", ".bashrc"] { try alias.write(to: root.appendingPathComponent("home/\(rc)"), atomically: true, encoding: .utf8) }
        try fake("claude", "echo \"$OPENSPOT_ACCOUNT\" > '\(root.path)/account'")
        try await lookForAgents()

        let output = try await newSpot().answer("describe", timeout: 60)
        _ = try? await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=claude-personal\nsetting.place=openspot\n", timeout: 60)

        XCTAssertTrue(options(of: "agent", in: output.parts).map(\.id).contains("claude-personal"), "\(options(of: "agent", in: output.parts))")
        XCTAssertEqual(try saved("account"), "personal\n")
    }

    func testWhileTheFirstOpenFindsTheAgentsTheWholeFormShowsWithItsChoicesLoading() async throws {
        let go = root.appendingPathComponent("go")
        try fake("mdfind", "while [ ! -e '\(go.path)' ]; do sleep 0.05; done")
        try forgetWays()

        try await TestEnvironment.with([:]) {
            let runs = SpotRuns(environment: TestEnvironment.values)
            defer { runs.quit() }
            runs.panelOpened()
            let run = runs.run(for: try newSpot())
            run.open {}
            let parts = { run.panel?.parts ?? [] }

            try await wait("the form while it looks") { parts().contains { $0.id == "agent" } }
            XCTAssertEqual(parts().map(\.id), ["describe", "agent", "place", "make-0", "copy"])
            XCTAssertEqual(options(of: "agent", in: parts()), [])
            XCTAssertEqual(options(of: "place", in: parts()), [])

            FileManager.default.createFile(atPath: go.path, contents: Data())
            try await wait("the agents") { !self.options(of: "agent", in: parts()).isEmpty }
        }
    }

    func testAnAgentBeyondClaudeAndCodexShowsWithItsMarkWhenTheShellRunsIt() async throws {
        try fake("pi", "exit 0")
        try fake("defaults", "exit 1")
        try await lookForAgents()

        let output = try await newSpot().answer("describe", timeout: 60)

        let pi = options(of: "agent", in: output.parts).first { $0.id == "pi" }
        XCTAssertEqual(pi?.title, "Pi", "\(options(of: "agent", in: output.parts))")
        XCTAssertEqual(pi?.icon?.image.map { URL(fileURLWithPath: $0).pathComponents.suffix(2).joined(separator: "/") }, "light/pi.png")
    }

    func testACommandOfThePersonsOwnIsAnAgentThatWorksOnlyInATerminalUnlessItRunsClaude() async throws {
        try await lookForAgents()

        let own = try await newSpot().answer("describe", input: "setting.custom=myagent --fast\nsetting.agent=custom\n", timeout: 60)

        XCTAssertEqual(options(of: "agent", in: own.parts).first { $0.id == "custom" }?.title, "myagent")
        XCTAssertFalse(options(of: "place", in: own.parts).contains { $0.id == "openspot" }, "\(options(of: "place", in: own.parts))")

        try fake("claude", "echo \"$@\" > '\(root.path)/args'")
        _ = try? await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.custom=claude --model opus\nsetting.agent=custom\nsetting.place=openspot\n", timeout: 60)

        let args = try saved("args")
        XCTAssertTrue(args.hasPrefix("--model opus -p"), args)
    }

    private func fakeApp(_ name: String, id: String) throws -> URL {
        let app = root.appendingPathComponent("\(name).app")
        try FileManager.default.createDirectory(at: app.appendingPathComponent("Contents"), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id], format: .xml, options: 0)
            .write(to: app.appendingPathComponent("Contents/Info.plist"))
        return app
    }

    private func opened(_ ready: (SpotRun) -> Bool) async throws -> SpotRun {
        let runs = SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers)
        addTeardownBlock { @MainActor in runs.quit() }
        runs.panelOpened()
        let run = runs.run(for: try newSpot())
        run.open {}
        try await wait("the form", seconds: 60) { ready(run) }
        return run
    }

    private func lookForAgents() async throws {
        try forgetWays()
        let run = try await opened { !self.options(of: "agent", in: $0.panel?.parts ?? []).isEmpty && !$0.isShowing }
        run.close()
    }

    private func forgetWays() throws {
        let paths = FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? []
        for path in paths where path.hasSuffix("/ways") { try FileManager.default.removeItem(at: root.appendingPathComponent(path)) }
    }

    private func options(of id: String, in parts: [SpotPart]) -> [SpotPart.Option] {
        guard case .menu(let options, _) = parts.first(where: { $0.id == id })?.control else { return [] }
        return options
    }

    func testTheFieldKeepsTheWordsThatThePersonTypesAcrossAReadAndACall() async throws {
        let spot = try newSpot()

        for action in ["show", "describe"] {
            let output = try await spot.answer(action, input: "input.describe=Show the weather\\nin Kyiv\n", timeout: 60)
            XCTAssertEqual(output.parts.first?.value, "Show the weather\nin Kyiv", action)
        }
    }

    func testEverySearchEndsWithARowThatMakesASpotOfTheTypedWords() async throws {
        let make = try spot("make")

        let rows = try await make.answer("search", input: "input.openspot.query= time in kyiv \n", timeout: 60).answers

        XCTAssertEqual(make.url.pathExtension, SpotFile.inlineExtension)

        XCTAssertEqual(rows.map(\.run), ["time in kyiv"])
        XCTAssertEqual(rows.map(\.title), ["Make a spot"])
        XCTAssertEqual(rows.map(\.subtitle), ["time in kyiv"])
    }

    func testAPickOfMakeASpotOpensTheSheetWithTheTypedWords() async throws {
        let spot = try newSpot()
        let inner = tools.appendingPathComponent("openspot-inner")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: inner)
        try fake("openspot", "[ \"$1 $2\" = 'spot open' ] && { echo \"$*\" > '\(root.path)/opened'; exit 0; }\nexec '\(inner.path)' \"$@\"")

        runs.take(try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan())
        try await self.spot("make").perform("press", input: "input.openspot.item=time in kyiv\n", timeout: 60)

        try await wait("the sheet opens") { (try? self.saved("opened")) == "spot open \(spot.id) --query time in kyiv\n" }
        XCTAssertEqual(effects(), [])
        let sheet = try await spot.answer(ScriptEntry.show.name, input: "input.describe=old\ninput.openspot.event=openspot.sheet.open\ninput.openspot.query=time in kyiv\n", timeout: 60)
        XCTAssertEqual(sheet.parts.first?.value, "time in kyiv")
    }

    func testTheWordsLiveOnlyInTheFormSoANewOpenStartsEmptyAndClearEmptiesThem() async throws {
        let spot = try newSpot()
        let typed = try await spot.answer("describe", input: "input.describe=A list of my repos\n", timeout: 60)
        XCTAssertEqual(typed.parts.first?.value, "A list of my repos")

        let reopened = try await spot.answer(ScriptEntry.show.name, timeout: 60)
        XCTAssertEqual(reopened.parts.first?.value ?? "", "")

        let cleared = try await spot.answer("clear", input: "input.describe=A list of my repos\n", timeout: 60)
        XCTAssertEqual(cleared.parts.first?.value ?? "", "")
        XCTAssertEqual(cleared.actions.map(\.title), ["Clear", "Read the guide", "Builds", "Open spots folder"])
    }

    func testTheAgentAndTheAppOfTheFormStandOverThoseOfTheSettings() async throws {
        try fake("codex", "exit 0")
        try await lookForAgents()
        let settings = "setting.agent=claude\nsetting.place=openspot\n"

        let typed = try await newSpot().answer("describe", input: "input.describe=A timer\ninput.agent=codex\ninput.place=term-terminal\n" + settings, timeout: 60)
        let first = try await newSpot().answer(ScriptEntry.show.name, input: "setting.agent=codex\nsetting.place=term-terminal\n", timeout: 60)

        for form in [typed, first] {
            XCTAssertEqual(form.parts.first { $0.id == "agent" }?.value, "codex")
            XCTAssertEqual(form.parts.first { $0.id == "place" }?.value, "term-terminal")
        }
    }

    func testOnlyAnOpenLooksForTheAgents() async throws {
        let looks = root.appendingPathComponent("looks")
        try fake("mdfind", "echo look >> '\(looks.path)'")

        _ = try await newSpot().answer("describe", input: "input.describe=A timer\n", timeout: 60)
        _ = try await newSpot().answer("new.build", input: "input.describe=A timer\n", timeout: 60)
        try forgetWays()
        let typed = try await newSpot().answer("describe", input: "input.describe=A timer\n", timeout: 60)

        XCTAssertFalse(FileManager.default.fileExists(atPath: looks.path))
        XCTAssertEqual(typed.parts.map(\.id), ["describe", "agent", "place", "make-0", "copy"])
        XCTAssertEqual(typed.parts.first?.value, "A timer")
        XCTAssertEqual(options(of: "agent", in: typed.parts), [])

        try await lookForAgents()
        XCTAssertTrue(FileManager.default.fileExists(atPath: looks.path))
    }

    func testWordsTypedWhileTheFirstOpenLooksStayAndTheAgentsLand() async throws {
        let go = root.appendingPathComponent("go")
        try fake("mdfind", "while [ ! -e '\(go.path)' ]; do sleep 0.05; done")
        try forgetWays()
        let run = try await opened { $0.panel?.parts.isEmpty == false }

        run.set(try XCTUnwrap(run.panel?.parts.first), to: "A timer")
        FileManager.default.createFile(atPath: go.path, contents: Data())

        try await wait("the agents", seconds: 60) { !self.options(of: "agent", in: run.panel?.parts ?? []).isEmpty }
        XCTAssertEqual(run.panel?.parts.first?.value, "A timer")
    }

    func testTheWordsOfABuildThatRunsLeaveTheForm() async throws {
        try fake("claude", "while [ ! -e '\(root.path)/go' ]; do sleep 0.05; done; exit 1")
        let build = Task { try? await newSpot().answer("make", input: "input.describe=Log my\\nrun distance\nsetting.agent=claude\nsetting.place=openspot\n", timeout: 60) }
        try await wait("the build runs", seconds: 60) {
            let paths = FileManager.default.enumerator(atPath: self.root.path)?.allObjects as? [String] ?? []
            return paths.contains { $0.contains("/builds/b") && $0.hasSuffix("/state") && (try? self.saved($0)) == "running" }
        }

        let sent = try await newSpot().answer("new.build", input: "input.describe=Log my\\nrun distance\n", timeout: 60)
        let other = try await newSpot().answer("new.build", input: "input.describe=Log my run\n", timeout: 60)
        FileManager.default.createFile(atPath: root.appendingPathComponent("go").path, contents: Data())
        _ = await build.value

        XCTAssertEqual(sent.parts.first?.value ?? "", "")
        XCTAssertEqual(other.parts.first?.value, "Log my run")
    }

    func testCopyPromptWithWordsCopiesThePromptThatBuildsTheSpotToTheEnd() async throws {
        let spot = try newSpot()

        try await spot.perform("copy", input: "input.describe=Show the weather\\nin Kyiv\n", timeout: 60)

        XCTAssertEqual(effects(), ["notify \(SpotPrompt.copied)"])
        let prompt = try saved("clipboard")
        XCTAssertTrue(prompt.hasSuffix("<request>\nShow the weather\nin Kyiv\n</request>"), prompt)
        XCTAssertTrue(prompt.contains(SpotPrompt.finishNew), prompt)
        XCTAssertTrue(prompt.contains(spots.path))
        XCTAssertEqual(try SpotsFolder(url: spots).scan().spots, [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("opened").path))
    }

    func testEachPromptSentIsKeptInTheTimelineWithTheSpotItChanges() async throws {
        try "#!/bin/sh\necho\n".writeScript(to: spots.spotFile("weather"), toml: "title = 'Weather'")
        try fake("claude", "cat > /dev/null")
        try forgetWays()

        try await newSpot().perform("copy", input: "input.describe=Show the weather\\nin Kyiv\n", timeout: 60)
        _ = try? await newSpot().answer("make", input: "input.describe=Log my run distance\nsetting.agent=claude\nsetting.place=openspot\n", timeout: 60)
        _ = try await edit(try editSheet(of: "weather"), "copy", input: "input.describe=Add a refresh button\n")
        _ = try await edit(try editSheet(of: "weather"), "copy", input: "input.describe=\n")

        let kept = try XCTUnwrap(runs.timeline.list(Timeline.Query(), at: Date()))
        XCTAssertEqual(kept.map(\.value), ["Add a refresh button", "Log my run distance", "Show the weather\nin Kyiv"])
        XCTAssertEqual(kept.map { $0.tags ?? [] }, [["weather"], [], []])
    }

    func testABuildThatNoAgentTakesKeepsNoPrompt() async throws {
        let paths = FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? []
        for path in paths where path.hasSuffix("/ways") { try "x|X\n".write(to: root.appendingPathComponent(path), atomically: true, encoding: .utf8) }

        _ = try? await newSpot().answer("make", input: "input.describe=Log my run distance\n", timeout: 60)

        XCTAssertEqual(runs.timeline.list(Timeline.Query(), at: Date())?.map(\.value) ?? [], [])
    }

    func testCopyPromptWithAnEmptyFieldAsksForTheWordsAndCopiesNothing() async throws {
        do {
            try await newSpot().perform("copy", input: "input.describe=  \n", timeout: 60)
            XCTFail("expected a fault")
        } catch {
            XCTAssertEqual((error as? SpotError)?.reason, SpotPrompt.wordsNeeded)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("clipboard").path))
    }

    func testTheWordsOfTheFieldReachThePressAndTheButtonSaysCopiedThenCopyPromptAgain() async throws {
        let runs = SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers)
        defer { runs.quit() }
        runs.panelOpened()
        let run = runs.run(for: try newSpot())
        run.open {}
        try await wait("the panel", seconds: 60) { run.panel != nil }
        let panel = try XCTUnwrap(run.panel)
        run.set(try XCTUnwrap(panel.parts.first), to: "Show the weather here")
        XCTAssertEqual(run.panel?.parts.first?.value, "Show the weather here")

        run.press(try XCTUnwrap(panel.parts.first { $0.id == "copy" }))

        try await wait("the copied prompt", seconds: 60) { (try? self.saved("clipboard"))?.hasSuffix("</request>") == true }
        XCTAssertTrue(try saved("clipboard").hasSuffix("<request>\nShow the weather here\n</request>"))
        let copy = { run.panel?.parts.first { $0.id == "copy" } }
        try await wait("✓ Copied", seconds: 60) { copy()?.title == "✓ Copied" }
        XCTAssertEqual(copy()?.title, "✓ Copied")
        XCTAssertEqual(copy()?.press, .line)
        XCTAssertEqual(run.panel?.parts.first?.value, "Show the weather here")
        try await wait("Copy prompt", seconds: 60) { copy()?.title == "Copy prompt" }
        XCTAssertEqual(copy()?.title, "Copy prompt")
        XCTAssertEqual(run.panel?.parts.first?.value, "Show the weather here")
    }

    private func editSheet(of id: String) throws -> Spot {
        let place = SpotsFolder(url: spots, core: core)
        let owner = try XCTUnwrap(try place.scan().scripts.first { $0.id == id })
        return try XCTUnwrap(try newSpot().editSheet(of: owner, isOwn: !place.isCore(owner)))
    }

    private func edit(_ sheet: Spot, _ action: String, input: String? = nil, variables: [String: String] = [:]) async throws -> String {
        try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: sheet, action, input: input, limit: 60, variables: variables)
    }

    func testTheEditSheetIsTheSameFormForAChangeWithOpenInEditor() async throws {
        try "#!/bin/sh\necho\n".writeScript(to: spots.spotFile("weather"), toml: "title = 'Weather'")
        let sheet = try editSheet(of: "weather")

        let output = Frame(text: try await edit(sheet, ScriptEntry.show.name))

        XCTAssertEqual(sheet.name, "Edit Weather")
        XCTAssertEqual(output.parts.prefix(3).map(\.id), ["describe", "agent", "place"])
        XCTAssertEqual(output.fields.first?.block.value("variant"), "multiline")
        XCTAssertEqual(output.parts.first?.control, .text("", placeholder: "Describe a change to weather", isReadOnly: false))
        XCTAssertEqual(output.parts.first { $0.id == "copy" }?.title, "Copy prompt")
        let change = try XCTUnwrap(output.parts.first { $0.id.hasPrefix("change-") })
        XCTAssertEqual(change.title, "Build")
        XCTAssertEqual(output.tree.look(of: change.id), .strong)
        XCTAssertEqual(change.key, ActionKey(name: "return", isCommand: true))
        XCTAssertEqual(output.actions.map(\.title), ["Clear", "Open in editor", "Read the guide"])

        _ = try await edit(sheet, "editor")
        XCTAssertEqual(try saved("opened"), "-t \(spots.spotFile("weather").path)\n")
    }

    func testAChangeOnTheEditSheetKeepsTheChosenAgentWhenItsSheetDrawsAgain() async throws {
        try "#!/bin/sh\necho\n".writeScript(to: spots.spotFile("weather"), toml: "title = 'Weather'")
        try fake("codex", "cat > /dev/null")
        try forgetWays()

        let output = Frame(text: try await edit(try editSheet(of: "weather"), "make", input: "input.describe=Add a refresh button\nsetting.agent=codex\nsetting.place=openspot\n"))

        XCTAssertEqual(output.parts.first { $0.id == "agent" }?.value, "codex")
    }

    func testCopyPromptOnAnEditSheetCopiesTheChangeOfTheSpotsFileToTheEnd() async throws {
        try "#!/bin/sh\necho\n".writeScript(to: spots.spotFile("weather"), toml: "title = 'Weather'")

        _ = try await edit(try editSheet(of: "weather"), "copy", input: "input.describe=Add a refresh button\n")

        let prompt = try saved("clipboard")
        XCTAssertTrue(prompt.contains(spots.spotFile("weather").path), prompt)
        XCTAssertTrue(prompt.contains(SpotPrompt.finishChange), prompt)
        XCTAssertTrue(prompt.hasSuffix("<request>\nAdd a refresh button\n</request>"), prompt)
        XCTAssertFalse(prompt.contains("comes with Openspot"))
    }

    func testCopyPromptOnAnEmptyEditSheetAsksForAReviewWithTheLastFailure() async throws {
        try "#!/bin/sh\necho\n".writeScript(to: spots.spotFile("weather"), toml: "title = 'Weather'")

        _ = try await edit(try editSheet(of: "weather"), "copy", input: "input.describe=\n", variables: ["OPENSPOT_EDIT_FAILURE": "The server did not answer."])

        let prompt = try saved("clipboard")
        XCTAssertTrue(prompt.contains("The server did not answer."), prompt)
        XCTAssertTrue(prompt.hasSuffix("<request>\n\(SpotPrompt.review)\n</request>"), prompt)
    }

    func testTheActionsOpenTheGuideAndTheFolder() async throws {
        let spot = try newSpot()

        try await spot.perform("guide", timeout: 60)
        XCTAssertTrue(try saved("opened").contains("DOCS.md"))

        try await spot.perform("folder", timeout: 60)
        XCTAssertTrue(try saved("opened").contains(spots.path))
    }

    func testAnUnknownCallFails() async throws {
        do {
            _ = try await newSpot().perform("gone", timeout: 60)
            XCTFail("expected a fault")
        } catch {
            XCTAssertEqual((error as? SpotError)?.reason, "New spot cannot do that.")
        }
    }


}
