import XCTest
@testable import OpenspotCore

final class SpotAPITests: XCTestCase {
    private final class Login: @unchecked Sendable {
        var isOn = false
    }

    private var root: URL!
    private var spots: URL!
    private var core: URL!
    private let app = FakeRunningApp()

    private var file: ConfigFile {
        ConfigFile(url: root.appendingPathComponent("config.toml"))
    }

    private var environment: [String: String] {
        ["OPENSPOT_CONFIG": root.path, "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CORE": core.path]
    }

    override func setUpWithError() throws {
        root = try temporaryFolder(named: "spot-api-\(UUID().uuidString.prefix(8))")
        spots = root.appendingPathComponent("spots")
        core = root.appendingPathComponent("core")
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
    }

    private func answer(_ arguments: [String], host: Mac = Mac(), app: (any RunningApp)? = nil, reason: String? = nil) async throws -> CommandAnswer {
        let call = try XCTUnwrap(CommandLineCall(arguments: arguments, environment: environment, reason: reason))
        let work = try XCTUnwrap(CommandAPI(mac: host, places: .test(environment), app: app ?? self.app).work(for: call, request: .test(arguments, in: environment)))
        return await work()
    }

    private func appWork(_ arguments: [String]) throws -> CommandAPI.Work? {
        let call = try XCTUnwrap(CommandLineCall(arguments: arguments, environment: environment))
        return CommandAPI(mac: Mac(), places: .test(environment)).work(for: call, request: .test(arguments, in: environment))
    }

    private func json(_ arguments: [String]) async throws -> [[String: Any]] {
        let answer = try await answer(arguments)
        XCTAssertEqual(answer.code, 0, answer.errors)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(answer.output.utf8)) as? [[String: Any]])
    }

    func testTheListHoldsEachScriptWithItsCommandsSettingsAndKeys() async throws {
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("move"), toml: "title = 'Move'\nicon = 'macwindow'\n[actions.left]\ntitle = 'Left side'\n[settings]\nfolder = 'text'\n[on]\n'openspot.sheet.open' = true")
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("cups"), toml: "title = 'Cups'\nplaces = ['card', 'menubar']\n[on]\nevery = 60")
        try file.write(keys: [
            GlobalKey(spot: "move", act: .command("left"), trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+left")))),
            GlobalKey(spot: "move", act: .float, trigger: .shake)
        ])
        try file.showInMenuBar("cups", true)

        let spots = try await json(["spot", "list", "--json"])

        XCTAssertEqual(spots.map { $0["id"] as? String }, ["cups", "move"])
        let move = try XCTUnwrap(spots.last)
        XCTAssertEqual(move["name"] as? String, "Move")
        XCTAssertEqual(move["icon"] as? String, "macwindow")
        XCTAssertEqual(move["floatKey"] as? String, "shake")
        XCTAssertEqual((move["buttons"] as? [[String: Any]])?.first?["key"] as? String, "ctrl+option+left")
        XCTAssertEqual((move["fields"] as? [[String: Any]])?.map { $0["title"] as? String }, ["Folder"])
        XCTAssertEqual(spots.map { $0["places"] as? [String] }, [["panel", "desktop", "search", "menubar", "float"], ["panel", "desktop", "search", "float"]])
        XCTAssertEqual(spots.map { $0["inMenuBar"] as? Bool }, [true, false])
    }

    func testTheCoreListHoldsEachCoreSpotByNameAndWhetherAFileOfTheFolderTakesItsPlace() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("zebra.spot/zebra.sh"), toml: "detail = 'Open app'\nicon = 'star'")
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("apps.spot/apps.sh"))
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("files.spot/files.sh"))
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("cpu.spot/cpu.sh"), toml: "[on]\nevery = 5")
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("files"))

        let spots = try await json(["spot", "list", "--core", "--json"])

        XCTAssertEqual(spots.map { $0["name"] as? String }, ["Apps", "Files", "Zebra"])
        XCTAssertEqual(spots.map { $0["own"] as? Bool }, [false, true, false])
        XCTAssertEqual(spots.last?["detail"] as? String, "Open app")
        XCTAssertEqual(spots.last?["icon"] as? String, "star")
    }

    func testACoreSpotRefusesARemoveAnEditAndADeleteAndTheAppHearsNothing() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("apps.spot/apps.sh"))

        let remove = try await answer(["spot", "remove", "apps"])
        let edit = try await answer(["spot", "edit", "apps"])
        let prompt = try await answer(["spot", "prompt", "apps"])
        let delete = try await answer(["spot", "delete", "apps"])
        let change = try await answer(["prompt", "change", "apps"])

        XCTAssertEqual(remove.errors, "`apps` comes with Openspot, so it cannot be removed. Take it off the panel with its − in Arrange.\n")
        XCTAssertEqual(delete.errors, remove.errors)
        XCTAssertEqual(edit.errors, "`apps` comes with Openspot, so it cannot be edited. Run `openspot spot new <name>` to make a spot of your own.\n")
        XCTAssertEqual(prompt.errors, edit.errors)
        XCTAssertEqual(change.errors, edit.errors)
        XCTAssertEqual([remove, edit, prompt, delete, change].map(\.code), [1, 1, 1, 1, 1])
        let opened = await app.opened
        XCTAssertEqual(opened, [])
        XCTAssertTrue(FileManager.default.fileExists(atPath: core.appendingPathComponent("apps.spot/apps.sh").path))
    }

    func testThePromptToChangeASpotThatDoesNotLoadGivesTheReasonAndAsksToLoadIt() async throws {
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("weather"), toml: "size = 'huge'")

        let empty = try await answer(["prompt", "change", "weather", "--failure", "It broke"])
        let asked = try await answer(["prompt", "change", "weather", "Show the rain"])

        for prompt in [empty, asked] {
            XCTAssertEqual(prompt.code, 0, prompt.errors)
            XCTAssertTrue(prompt.output.contains(spots.spotFile("weather").path), prompt.output)
            XCTAssertTrue(prompt.output.contains("Weather has size = \"huge\"."), prompt.output)
            XCTAssertTrue(prompt.output.contains(SpotPrompt.loadAgain), prompt.output)
            XCTAssertFalse(prompt.output.contains("It broke"), prompt.output)
        }
        XCTAssertTrue(empty.output.contains("<request>\n\(SpotPrompt.loadAgain)\n</request>"), empty.output)
        XCTAssertTrue(asked.output.contains("<request>\nShow the rain\n</request>"), asked.output)
    }

    func testAFileOfTheFolderThatSharesTheIdOfACoreSpotIsNotLocked() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("apps.spot/apps.sh"))
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("apps"))

        let edit = try await answer(["spot", "edit", "apps"])

        XCTAssertEqual(edit.code, 0, edit.errors)
        let opened = await app.opened
        XCTAssertEqual(opened, ["edit apps"])
    }

    func testTheCoreListNamesTheUsesOfEachSpot() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("apps.spot/apps.sh"))
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("tab.spot/tab.sh"), toml: "uses = { calendar = '', apps = '' }")

        let spots = try await json(["spot", "list", "--core", "--json"])

        XCTAssertEqual(spots.map { $0["uses"] as? [String] }, [[], ["apps", "calendar"]])
    }

    func testEnabledNoLongerTurnsASpotAndLeavesThePanelAsItIs() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("apps.spot/apps.sh"))

        _ = try await answer(["setting", "set", "--spot", "apps", "enabled", "false"])

        XCTAssertEqual(file.read().arrangement.choices, [])
        let spots = try await json(["spot", "list", "--core", "--json"])
        XCTAssertNil(spots.first?["on"])
    }

    func testAListWithAnUnknownFlagIsUnknown() {
        XCTAssertEqual(CommandLineCall(arguments: ["spot", "list", "--all"], environment: [:])?.value as? CallFault, .unknown(["spot", "list", "--all"]))
    }

    func testTheSettingListHoldsAValueThatALoadedSpotKeepsAndNoneOfASpotThatIsGone() async throws {
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("repos"), toml: "title = 'Repos'")
        try file.set(setting: "folder", of: "repos", to: "~/Code")
        try file.set(setting: "editor", of: "gone", to: "Zed")

        let values = try await json(["setting", "list", "--json"]).filter { $0["kind"] as? String == "text" && ($0["item"] as? String)?.hasPrefix("openspot/") == false }

        XCTAssertEqual(values.map { $0["item"] as? String }, ["repos/folder"])
        XCTAssertEqual(values.map { $0["value"] as? String }, ["~/Code"])
    }

    func testKeySetGivesACommandAKeyAndTakesItAway() async throws {
        _ = try await answer(["setting", "set", "--spot", "move", "key.left", "ctrl+option+left"])
        _ = try await answer(["setting", "set", "--spot", "move", "key.left", "ctrl+option+up"])
        _ = try await answer(["setting", "set", "--spot", "move", "key.right", "ctrl+option+right"])

        XCTAssertEqual(file.read().keys.map(\.act), [.command("left"), .command("right")])
        XCTAssertEqual(file.read().keys.map(\.trigger.text), ["ctrl+option+up", "ctrl+option+right"])

        _ = try await answer(["setting", "set", "--spot", "move", "key.left"])

        XCTAssertEqual(file.read().keys.map(\.act), [.command("right")])
        let changes = await app.changes
        XCTAssertEqual(changes, 4)
    }

    func testAShakeTakesTheShakeFromTheKeyThatHadIt() async throws {
        _ = try await answer(["setting", "set", "--spot", "shelf", "float", "shake"])
        XCTAssertEqual(file.read().keys, [GlobalKey(spot: "shelf", act: .float, trigger: .shake)])

        _ = try await answer(["setting", "set", "--spot", "notes", "float", "shake"])

        XCTAssertEqual(file.read().keys, [GlobalKey(spot: "notes", act: .float, trigger: .shake)])
    }

    func testTheKeysOfTheAppTakeAKeyAndRefuseAShakeOrAKeyTheyCannotUse() async throws {
        _ = try await answer(["setting", "set", "--spot", "openspot", "panel-key", "k"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.url.path))

        let panel = try await answer(["setting", "set", "--spot", "openspot", "panel-key", "option+space"])
        let fix = try await answer(["setting", "set", "--spot", "openspot", "fix-key", "ctrl+option+f"])
        let shake = try await answer(["setting", "set", "--spot", "openspot", "panel-key", "shake"])
        let bad = try await answer(["setting", "set", "--spot", "move", "key.left", "k"])

        XCTAssertEqual(panel, CommandAnswer())
        XCTAssertEqual(fix, CommandAnswer())
        XCTAssertEqual(file.read().panelKey, Shortcut(text: "option+space"))
        XCTAssertEqual(file.read().fixKey, Shortcut(text: "ctrl+option+f"))
        XCTAssertEqual(shake.code, 1)
        XCTAssertEqual(shake.errors, "Openspot cannot use `shake`. Hold cmd, ctrl or option with a letter, a digit, a sign, an arrow, space, return or tab.\n")
        XCTAssertEqual(bad.code, 1)
        XCTAssertEqual(file.read().keys, [])
    }

    func testKeySetReadsItsWords() {
        XCTAssertEqual(CommandLineCall(arguments: ["setting", "set", "--spot", "a", "float"], environment: [:])?.value as? SettingCall, .key(spot: "a", act: .float, key: nil))
        XCTAssertEqual(CommandLineCall(arguments: ["setting", "set", "--spot", "a", "key.go", "cmd+k"], environment: [:])?.value as? SettingCall, .key(spot: "a", act: .command("go"), key: "cmd+k"))
        XCTAssertEqual(CommandLineCall(arguments: ["setting", "set", "--spot", "openspot", "panel-key"], environment: [:])?.value as? CallFault, .refused("`panel-key` needs a key, such as `openspot setting set --spot openspot panel-key ctrl+space`."))
    }

    func testMenuBarPutsASpotInAndTakesItOut() async throws {
        _ = try await answer(["setting", "set", "--spot", "cups", "menubar", "true"])
        XCTAssertEqual(file.read().arrangement.isOn(.menuBar, of: "cups", over: SpotChoices()), true)

        _ = try await answer(["setting", "set", "--spot", "cups", "menubar", "false"])

        XCTAssertEqual(file.read().arrangement.isOn(.menuBar, of: "cups", over: SpotChoices()), false)
        let changes = await app.changes
        XCTAssertEqual(changes, 2)
    }

    func testTheStatusOfTheAppNamesItsKeysAndWhatOnlyTheRunningAppKnows() async throws {
        try file.set("panel-key", to: "option+space")
        await app.set(update: "0.3.0", calls: 2, isFirstLaunch: true)

        let running = try await answer(["app", "status", "--json"])
        let alone = try await XCTUnwrap(appWork(["app", "status", "--json"]))()

        let status = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(running.output.utf8)) as? [String: Any])
        XCTAssertEqual(status["panel-key"] as? String, "option+space")
        XCTAssertEqual(status["fix-key"] as? String, "cmd+option+o")
        XCTAssertEqual(status["update"] as? String, "0.3.0")
        XCTAssertEqual(status["calls"] as? Int, 2)
        XCTAssertEqual(status["firstLaunch"] as? Bool, true)
        XCTAssertNil(status["login"])
        let quiet = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(alone.output.utf8)) as? [String: Any])
        XCTAssertNil(quiet["update"])
        XCTAssertNil(quiet["calls"])
        XCTAssertNotNil(quiet["version"])
        XCTAssertNotNil((quiet["macos"] as? String)?.wholeMatch(of: /\d+\.\d+(\.\d+)?/))
        XCTAssertFalse((quiet["model"] as? String ?? "").isEmpty)
    }

    func testLoginTurnsTheLoginItemOnAndOff() async throws {
        let state = Login()
        let host = Mac(login: { LoginItem(isOn: { state.isOn }, set: { state.isOn = $0 }) })

        _ = try await answer(["setting", "set", "--spot", "openspot", "login", "true"], host: host)
        XCTAssertTrue(state.isOn)
        let status = try await answer(["app", "status"], host: host)
        XCTAssertTrue(status.output.contains("login=true\n"), status.output)

        _ = try await answer(["setting", "set", "--spot", "openspot", "login", "false"], host: host)
        XCTAssertFalse(state.isOn)
        let none = try await answer(["setting", "set", "--spot", "openspot", "login", "true"])
        XCTAssertEqual(none.errors, "This copy of Openspot cannot open at login. Move it to Applications, then try again.\n")
    }

    func testAutoUpdateTurnsOffAndFailsInACopyThatDoesNotUpdate() async throws {
        _ = try await answer(["setting", "set", "--spot", "openspot", "auto-update", "false"])

        let rows = try await json(["setting", "list", "--spot", "openspot", "--json"])
        XCTAssertEqual(rows.first { $0["key"] as? String == "auto-update" }?["value"] as? String, "false")

        await app.dropUpdate()
        for arguments in [["setting", "set", "--spot", "openspot", "auto-update", "false"], ["update", "check"], ["update", "install"]] {
            let none = try await answer(arguments)
            XCTAssertEqual(none.errors, "This copy of Openspot does not update itself.\n")
        }
    }

    func testTheRunningAppChecksInstallsAndQuits() async throws {
        let none = try await answer(["update", "install"])
        XCTAssertEqual(none.errors, "No update is ready. Run `openspot update check` first.\n")
        await app.set(update: "0.3.0", calls: 0)

        _ = try await answer(["update", "check"])
        let install = try await answer(["update", "install"])
        _ = try await answer(["app", "quit"])

        XCTAssertEqual(install, CommandAnswer())
        let checks = await app.feed.checks
        let installs = await app.feed.installs
        let quits = await app.quits
        XCTAssertEqual(checks, 1)
        XCTAssertEqual(installs, 1)
        XCTAssertEqual(quits, 1)
    }

    func testWithNoRunningAppTheActsOfTheAppFail() async throws {
        for arguments in [["app", "quit"], ["update", "check"], ["update", "install"]] {
            let answer = try await XCTUnwrap(appWork(arguments))()
            let call = "openspot " + arguments.joined(separator: " ")
            XCTAssertEqual(answer.errors, "`\(call)` needs the Openspot app, and no app answers. Open Openspot, or quit it and open it again if it is open, then run `\(call)` again.\n", call)
            XCTAssertEqual(answer.code, 3)
        }
    }

    func testAReadCannotQuitOrRestartTheApp() {
        let read: [String: String] = [:]

        XCTAssertEqual(CommandLineCall(arguments: ["app", "quit"], environment: read, reason: "panel")?.value as? CallFault, .refused("`openspot app quit` ends Openspot, so it cannot run in a show. Run it from a pick or an action."))
        XCTAssertEqual(CommandLineCall(arguments: ["update", "install"], environment: read, reason: "panel")?.value as? CallFault, .refused("`openspot update install` restarts Openspot, so it cannot run in a show. Run it from a pick or an action."))
        XCTAssertEqual(CommandLineCall(arguments: ["app", "status"], environment: read, reason: "panel")?.value as? AppCall, .status(.frame))
    }

    func testTheRunningAppOpensASheetAReviewAndAChangeOfASetting() async throws {
        _ = try await answer(["spot", "open", "notes"])
        _ = try await answer(["spot", "push", "settings", "spot:notes", "--replace", "--title", "Notes"])
        _ = try await answer(["spot", "push", "notes"])
        _ = try await answer(["spot", "pop", "settings", "--all"])
        _ = try await answer(["spot", "pop", "settings"])
        _ = try await answer(["spot", "review", "apps"])
        let change = try await answer(["setting", "change", "--spot", "repos", "folder"])
        let gone = try await answer(["spot", "open", "gone"])
        let goneReview = try await answer(["spot", "review", "gone"])

        XCTAssertEqual(change, CommandAnswer())
        let opened = await app.opened
        XCTAssertEqual(opened, ["open notes", "push settings spot:notes replace Notes", "push notes", "pop settings all", "pop settings", "review apps", "change repos folder", "open gone", "review gone"])
        XCTAssertEqual(gone.errors, "Openspot has no spot `gone`. Run `openspot spot list` to see each one.\n")
        XCTAssertEqual(goneReview.code, 1)
        for arguments in [["spot", "open", "notes"], ["spot", "review", "apps"], ["setting", "change", "--spot", "a", "b"]] {
            let answer = try await XCTUnwrap(appWork(arguments))()
            XCTAssertEqual(answer.code, 3, arguments.joined(separator: " "))
        }
        XCTAssertEqual(CommandLineCall(arguments: ["spot", "open", "notes"], environment: [:], reason: "panel")?.value as? CallFault, .refused("`openspot spot open` opens the panel, so it cannot run in a show. Run it from a pick or an action."))
    }

    func testTheRunningAppAsksForFilesForASpotThatTakesThem() async throws {
        let chose = try await answer(["spot", "choose", "shelf"])
        let gone = try await answer(["spot", "choose", "gone"])

        let opened = await app.opened
        XCTAssertEqual(chose, CommandAnswer())
        XCTAssertEqual(opened, ["choose shelf", "choose gone"])
        XCTAssertEqual(gone.errors, "Openspot has no spot `gone` that takes files. Add drop to its spot.toml.\n")
        XCTAssertEqual(CommandLineCall(arguments: ["spot", "choose", "shelf"], environment: [:], reason: "panel")?.value as? CallFault, .refused("`openspot spot choose` opens a window, so it cannot run in a show. Run it from a pick or an action."))
    }

    func testThePromptAsksForASpotInTheSpotsFolder() async throws {
        let answer = try await answer(["prompt", "new", "Show", "the weather"])

        XCTAssertTrue(answer.output.hasSuffix("<request>\nShow the weather\n</request>"))
        XCTAssertTrue(answer.output.contains(spots.path))
        XCTAssertTrue(answer.output.contains(SpotPrompt.finishNew))
    }

    func testThePromptChangeCallTakesTheSpotTheFailureAndTheWords() {
        XCTAssertEqual(CommandLineCall(arguments: ["prompt", "change", "weather", "Add", "a button"], environment: [:])?.value as? PromptCall, .change(id: "weather", words: "Add a button", failure: nil))
        XCTAssertEqual(CommandLineCall(arguments: ["prompt", "change", "weather", "--failure", "It broke"], environment: [:])?.value as? PromptCall, .change(id: "weather", words: "", failure: "It broke"))
        XCTAssertEqual(CommandLineCall(arguments: ["prompt", "change"], environment: [:])?.value as? CallFault, .unknown(["prompt", "change"]))
    }

    func testThePromptWithNoWordsAsksForThemAndPrintsNoPrompt() async throws {
        let answer = try await answer(["prompt", "new"])

        XCTAssertNotEqual(answer.code, 0)
        XCTAssertEqual(answer.output, "")
        XCTAssertTrue(answer.errors.contains(SpotPrompt.wordsNeeded), answer.errors)
    }
}
