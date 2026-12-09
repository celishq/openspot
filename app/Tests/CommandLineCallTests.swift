import XCTest
@testable import OpenspotCore

final class CommandLineCallTests: XCTestCase {
    private func parsed(_ arguments: [String], spot: String? = nil, reason: String? = nil) -> (any Equatable & Sendable)? {
        CommandLineCall(arguments: arguments, spot: spot, reason: reason)?.value
    }

    func testACapabilityStartsItsHelperWithACallThatTheUsageDoesNotList() {
        XCTAssertEqual(parsed(["helper", "translate"]) as? HelperCommand, .capability("translate"))
        XCTAssertFalse(CommandLineCall.usage.contains("helper"))
    }

    func testTheAppDrawsAPictureBookWithAHelperCallThatTheUsageDoesNotList() {
        XCTAssertEqual(parsed(["helper", "glyphs", "24", "19.2", "/tmp/book"]) as? HelperCommand, .glyphs(side: 24, fontSize: 19.2, path: "/tmp/book"))
        XCTAssertFalse(CommandLineCall.usage.contains("glyphs"))
    }

    func testPanelEditOpensEditSpots() {
        XCTAssertEqual(parsed(["panel", "edit"]) as? PanelCommand, .edit)
    }

    func testTimelineAddsListsForgetsAndRestores() {
        XCTAssertEqual(parsed(["timeline", "add", "text=a"]) as? TimelineCommand, .add(["text=a"]))
        XCTAssertEqual(parsed(["timeline", "list"]) as? TimelineCommand, .list(spot: nil, all: false, query: Timeline.Query()))
        XCTAssertEqual(
            parsed(["timeline", "list", "--all", "--within", "1d", "--search", "cafe", "--after", "ab12", "--limit", "5"]) as? TimelineCommand,
            .list(spot: nil, all: true, query: Timeline.Query(text: "since:1d cafe", after: "ab12", limit: 5))
        )
        XCTAssertEqual(parsed(["timeline", "list", "--spot", "clipboard"]) as? TimelineCommand, .list(spot: "clipboard", all: false, query: Timeline.Query()))
        XCTAssertEqual(parsed(["timeline", "list", "--all", "--about", "notes"]) as? TimelineCommand, .list(spot: nil, all: true, query: Timeline.Query(text: "spot:notes ")))
        XCTAssertEqual(parsed(["timeline", "get", "ab12"]) as? TimelineCommand, .get("ab12"))
        XCTAssertEqual(parsed(["timeline", "forget", "ab12"]) as? TimelineCommand, .forget("ab12"))
        XCTAssertEqual(parsed(["timeline", "restore", "ab12"]) as? TimelineCommand, .restore("ab12"))
    }

    func testStoreListsItsSpotsAndGetsOne() {
        XCTAssertEqual(parsed(["store", "list"]) as? StoreCommand, .list(.frame))
        XCTAssertEqual(parsed(["store", "list", "--json"]) as? StoreCommand, .list(.json))
        XCTAssertEqual(parsed(["store", "get", "timer"]) as? StoreCommand, .get("timer", isConfirmed: false))
        XCTAssertEqual(parsed(["store", "get", "timer", "--replace"]) as? StoreCommand, .get("timer", isConfirmed: false, clash: .replace))
        XCTAssertEqual(parsed(["store", "get", "timer", "--keep-both", "--yes"]) as? StoreCommand, .get("timer", isConfirmed: true, clash: .keepBoth))
        XCTAssertEqual(parsed(["store", "get", "timer", "--yes"]) as? StoreCommand, .get("timer", isConfirmed: true))
        XCTAssertEqual(parsed(["store", "update"]) as? StoreCommand, .update(nil, isConfirmed: false))
        XCTAssertEqual(parsed(["store", "update", "clock", "--yes"]) as? StoreCommand, .update("clock", isConfirmed: true))
        XCTAssertEqual(parsed(["store", "revert", "clock"]) as? StoreCommand, .revert("clock", isConfirmed: false))
        XCTAssertEqual(parsed(["store", "add", "/a"]) as? StoreCommand, .add("/a"))
        XCTAssertEqual(parsed(["store", "remove", "/a"]) as? StoreCommand, .remove("/a"))
        XCTAssertEqual(parsed(["store", "folders", "--json"]) as? StoreCommand, .folders(.json))
    }

    func testAccountPrintsItsFactsAndReachesTheKey() {
        XCTAssertEqual(parsed(["account", "show"]) as? AccountCommand, .status(.frame))
        XCTAssertEqual(parsed(["account", "show", "--json"], reason: "openspot.sheet.open") as? AccountCommand, .status(.json))
        XCTAssertEqual(parsed(["account", "new", "tony"]) as? AccountCommand, .make(handle: "tony"))
        XCTAssertEqual(parsed(["account", "sign-out"]) as? AccountCommand, .signOut)
        XCTAssertEqual(parsed(["account", "sync", "off"]) as? AccountCommand, .sync(false))
        XCTAssertTrue(CommandLineCall.usage.contains("openspot account show [--json]"))
    }

    func testEmojiCanNameATone() {
        XCTAssertEqual(parsed(["emoji", "list"]) as? EmojiCommand, .rows(tone: .none))
        XCTAssertEqual(parsed(["emoji", "list", "--tone", "medium-dark"]) as? EmojiCommand, .rows(tone: .mediumDark))
    }

    func testSymbolsTakeNoOptions() {
        XCTAssertEqual(parsed(["symbols", "list"]) as? SymbolsCommand, .rows)
    }

    func testThePlaygroundCanNameAPage() {
        XCTAssertEqual(parsed(["playground", "open"]) as? PlaygroundCommand, .open(nil))
        XCTAssertEqual(parsed(["playground", "open", "block/text"]) as? PlaygroundCommand, .open("block/text"))
    }

    func testARenderNamesItsFile() {
        let renders: [([String], RenderCommand?)] = [
            (["render", "sheet", "a.png"], .sheet("a.png", view: nil)),
            (["render", "sheet", "--view", "cups.swift", "a.png"], .sheet("a.png", view: "cups.swift")),
            (["render", "card", "wide", "a.png"], .card(.wide, "a.png")),
            (["render", "panel", "a.png"], .panel("a.png")),
            (["render", "panel", "--arrange", "--search", "sn", "--swap", "clock", "a.png"], .panel("a.png", scene: PanelScene(arranging: .full, search: "sn", swap: "clock"))),
            (["render", "panel", "--search", "home city", "--light", "a.png"], .panel("a.png", scene: PanelScene(search: "home city", isLight: true))),
            (["render", "panel", "--swap", "clock", "a.png"], nil),
            (["render", "panel", "--hold", "a.png"], .panel("a.png", scene: PanelScene(arranging: .quick))),
            (["render", "panel", "--arrange", "--hold", "a.png"], nil),
            (["render", "store", "a.png"], .store("a.png")),
            (["render", "store", "--add", "github", "--link", "a/b", "a.png"], .store("a.png", scene: StoreScene(add: "github", link: "a/b"))),
            (["render", "store", "--add", "relay", "a.png"], nil),
            (["render", "store", "--spot", "clock", "--sample", "2-late", "--sheet", "a.png"], .store("a.png", scene: StoreScene(spot: "clock", sample: "2-late", isSheet: true))),
            (["render", "store", "--sheet", "a.png"], nil),
            (["render", "store", "--spot", "clock", "--modal", "a.png"], .store("a.png", scene: StoreScene(spot: "clock", isModal: true))),
            (["render", "store", "--modal", "a.png"], nil),
            (["render", "store", "--sample", "2-late", "a.png"], nil),
            (["render", "store", "--spot", "clock", "--light", "a.png"], .store("a.png", scene: StoreScene(spot: "clock", isLight: true))),
            (["render", "settings", "a.png"], .settings(at: nil, path: "a.png", isLight: false)),
            (["render", "settings", "--at", "access/screen", "--light", "a.png"], .settings(at: "access/screen", path: "a.png", isLight: true)),
            (["render", "settings", "--at", "spot/clock", "--smallest", "a.png"], .settings(at: "spot/clock", path: "a.png", isLight: false, isSmallest: true)),
            (["render", "playground", "--at", "block/text", "a.png"], .playground(at: PlaygroundPlace(.block, "text"), path: "a.png", isLight: false)),
            (["render", "spot", "weather", "a.png"], .spot(id: "weather", size: nil, path: "a.png")),
            (["render", "spot", "weather", "--card", "wide", "a.png"], .spot(id: "weather", size: .wide, path: "a.png")),
            (["render", "spot", "weather", "--light", "a.png"], .spot(id: "weather", size: nil, path: "a.png", isLight: true)),
            (["render", "spot", "weather", "--card", "wide", "--light", "a.png"], .spot(id: "weather", size: .wide, path: "a.png", isLight: true)),
            (["render", "spot", "weather", "--sample", "1-sunny", "--card", "wide", "a.png"], .spot(id: "weather", size: .wide, sample: "1-sunny", path: "a.png")),
        ]
        for (arguments, render) in renders {
            XCTAssertEqual(parsed(arguments) as? RenderCommand, render, arguments.joined(separator: " "))
        }
    }

    func testTheSpotNounMakesRunsShowsAndLogsOneSpot() {
        XCTAssertEqual(parsed(["guide"]) as? GuideCommand, .map)
        let calls: [([String], SpotCommand?)] = [
            (["spot", "new", "Weather"], .new(name: "Weather", starter: .button)),
            (["spot", "new", "Weather", "--from", "list"], .new(name: "Weather", starter: .list)),
            (["spot", "run", "weather"], .run(id: "weather", arguments: [])),
            (["spot", "run", "weather", "open", "today"], .run(id: "weather", arguments: ["open", "today"])),
            (["spot", "run", "weather", "clear", "--dry-run"], .run(id: "weather", arguments: ["clear"], isDryRun: true)),
            (["spot", "open", "weather", "--select"], .show("weather")),
            (["spot", "open", "settings", "--at", "spot/notes"], nil),
            (["spot", "settings", "weather"], nil),
            (["spot", "allow", "weather"], nil),
            (["spot", "allow", "weather", "clipboard"], .allow("weather", use: "clipboard")),
            (["spot", "edit", "weather"], .act(.edit, "weather")),
            (["spot", "prompt", "weather"], .act(.prompt, "weather")),
            (["spot", "share", "weather"], .act(.share, "weather")),
            (["spot", "delete", "weather"], .act(.delete, "weather")),
            (["spot", "log", "weather"], .log("weather")),
            (["spot", "stats"], .stats(days: 1, spot: nil, format: .frame)),
            (["spot", "stats", "--days", "7", "--spot", "home/coffee", "--json"], .stats(days: 7, spot: "home/coffee", format: .json)),
            (["spot", "stats", "--days", "1000000"], .stats(days: 90, spot: nil, format: .frame)),
            (["spot", "stats", "--by", "version", "--openmetrics"], .stats(days: 1, spot: nil, format: .metrics, byVersion: true)),
        ]
        for (arguments, call) in calls {
            XCTAssertEqual(parsed(arguments) as? SpotCommand, call, arguments.joined(separator: " "))
        }
    }

    func testACheckCanPrintJSON() {
        XCTAssertEqual(parsed(["check", "spots", "--json"]) as? CheckCommand, .folder(nil, form: .json))
        XCTAssertEqual(parsed(["check", "spots", "--json", "spots"]) as? CheckCommand, .folder("spots", form: .json))
    }

    func testNoArgumentsStartTheApp() {
        XCTAssertNil(CommandLineCall(arguments: []))
    }

    func testReadsEachCall() {
        XCTAssertEqual(parsed(["check", "spots"]) as? CheckCommand, .folder(nil, form: .frame))
        XCTAssertEqual(parsed(["check", "spots", "/a"]) as? CheckCommand, .folder("/a", form: .frame))
        XCTAssertEqual(parsed(["color", "pick"]) as? ColorCommand, .pick)
        XCTAssertEqual(parsed(["folder", "pick"]) as? FolderCommand, .pick)
        XCTAssertEqual(parsed(["clipboard", "copy", "/a b.mov"]) as? ClipboardCommand, .copy(.file("/a b.mov")))
        XCTAssertEqual(parsed(["clipboard", "paste"]) as? ClipboardCommand, .paste(nil))
        XCTAssertEqual(parsed(["clipboard", "paste", "a.txt"]) as? ClipboardCommand, .paste(.file("a.txt")))
        XCTAssertEqual(parsed(["clipboard", "paste", "--text", "hi"]) as? ClipboardCommand, .paste(.text("hi")))
        XCTAssertEqual(parsed(["clipboard", "copy"]) as? ClipboardCommand, .copy(.input))
        XCTAssertEqual(parsed(["clipboard", "copy", "--text", "rgb(255 0 0)"]) as? ClipboardCommand, .copy(.text("rgb(255 0 0)")))
        XCTAssertEqual(parsed(["clipboard", "read"]) as? ClipboardCommand, .read(within: nil))
        XCTAssertEqual(parsed(["translate", "languages"]) as? TranslateCommand, .languages)
        XCTAssertEqual(parsed(["translate", "text"]) as? TranslateCommand, .text(from: nil, to: nil))
        XCTAssertEqual(parsed(["translate", "text", "--from", "ru", "--to", "en"]) as? TranslateCommand, .text(from: "ru", to: "en"))
        XCTAssertEqual(parsed(["translate", "text", "--from", "auto", "--to", "en"]) as? TranslateCommand, .text(from: nil, to: "en"))
        XCTAssertEqual(parsed(["--help"]) as? HelpCommand, .list)
    }

    func testHelpCanNameTheNounWhoseGuideItPrints() {
        XCTAssertEqual(parsed(["help"]) as? HelpCommand, .list)
        XCTAssertEqual(parsed(["help", "reminders"]) as? HelpCommand, .verbs("reminders", verb: []))
        XCTAssertTrue(CommandLineCall.usage.contains("openspot help [noun [verb]] [--json]"))
        XCTAssertTrue(CommandHelp(nouns: CommandNoun.all).entries.first { $0.command == "openspot help" }?.about.contains("its page of the guide, when it has one.") == true)
        XCTAssertFalse(CommandLineCall.usage.hasSuffix("\n\n"))
    }

    func testASettingBelongsToTheSpotThatRunsTheCommand() {
        XCTAssertEqual(parsed(["setting", "get", "folder"], spot: "repos") as? SettingCommand, .get(spot: "repos", key: "folder"))
        XCTAssertEqual(parsed(["setting", "set", "folder", "/a b"], spot: "repos") as? SettingCommand, .set(spot: "repos", key: "folder", value: "/a b"))
        XCTAssertEqual(parsed(["setting", "set", "folder"], spot: "repos") as? SettingCommand, .set(spot: "repos", key: "folder", value: nil))
        XCTAssertEqual(parsed(["setting", "get", "--spot", "home/coffee", "size"], spot: "repos") as? SettingCommand, .get(spot: "home/coffee", key: "size"))
        XCTAssertEqual(parsed(["setting", "get"], spot: "repos") as? CallFault, .unknown(["setting", "get"]))
        XCTAssertEqual(parsed(["setting", "set", "a", "b", "c"], spot: "repos") as? CallFault, .unknown(["setting", "set", "a", "b", "c"]))
    }

    func testASettingWithNoSpotIsRefused() {
        let refusal = CallFault.refused("`openspot setting` needs a spot. Run it from a spot, or name one with `--spot <id>`.")
        XCTAssertEqual(CommandLineCall(arguments: ["setting", "get", "folder"], environment: [:])?.value as? CallFault, refusal)
        XCTAssertEqual(parsed(["setting", "get", "folder"], spot: "") as? CallFault, refusal)
    }

    func testAWindowCallReadsItsFrames() {
        XCTAssertEqual(parsed(["window", "frame"]) as? WindowCommand, .frame)
        XCTAssertEqual(parsed(["window", "move", "-1440", "25", "720", "900"]) as? WindowCommand, .move(WindowMove(words: ["-1440", "25", "720", "900"])!))
        XCTAssertEqual(parsed(["window", "move", "0 0 1/4 1", "0 0 1/3 1"]) as? WindowCommand, .move(WindowMove(words: ["0", "0", "1/4", "1", "0", "0", "1/3", "1"])!))
        XCTAssertTrue(CommandLineCall.usage.contains("openspot window move frame..."))
    }

    func testAScreenCallReadsItsWords() {
        XCTAssertEqual(parsed(["screen", "sources"]) as? ScreenCommand, .sources)
        XCTAssertEqual(parsed(["screen", "shot"]) as? ScreenCommand, .shot(ScreenCapture()))
        XCTAssertEqual(parsed(["screen", "shot", "window:front", "a.png"]) as? ScreenCommand, .shot(ScreenCapture(source: .window(.front), file: "a.png")))
        XCTAssertEqual(parsed(["screen", "record", "start", "display:1", "mic", "talk.mp4"]) as? ScreenCommand, .recordStart(ScreenCapture(source: .display(1), inputs: [.mic(nil)], file: "talk.mp4")))
        XCTAssertEqual(parsed(["screen", "record", "stop"]) as? ScreenCommand, .recordStop)
    }

    func testACalendarCallReadsItsDaysAndHiddenCalendars() {
        XCTAssertEqual(parsed(["calendar", "events", "--days", "2", "--all", "--hide", "A8E2", "--hide", "B1"]) as? CalendarCommand, .events(days: 2, hidden: ["A8E2", "B1"], isAll: true))
        XCTAssertEqual(parsed(["calendar", "show", "event:3F2A/1794300000"]) as? CalendarCommand, .show(id: "event:3F2A/1794300000"))
    }

    func testARemindersCallReadsItsWords() {
        XCTAssertEqual(parsed(["reminders", "due", "--days", "2", "--hide", "7D10"]) as? RemindersCommand, .due(days: 2, hidden: ["7D10"]))
        XCTAssertEqual(parsed(["reminders", "done", "reminder:9C41"]) as? RemindersCommand, .done(id: "reminder:9C41", isDone: true))
        XCTAssertEqual(parsed(["reminders", "done", "reminder:9C41", "false"]) as? RemindersCommand, .done(id: "reminder:9C41", isDone: false))
        XCTAssertEqual(parsed(["reminders", "show", "reminder:9C41"]) as? RemindersCommand, .show(id: "reminder:9C41"))
        XCTAssertEqual(parsed(["reminders", "show"]) as? RemindersCommand, .show(id: nil))
    }

    func testAnAddJoinsItsWords() {
        XCTAssertEqual(parsed(["calendar", "add", "Lunch", "tomorrow", "13:00"]) as? CalendarCommand, .add(words: "Lunch tomorrow 13:00", isDry: false))
        XCTAssertEqual(parsed(["reminders", "add", "Call mom"]) as? RemindersCommand, .add(words: "Call mom", isDry: false))
        XCTAssertEqual(
            parsed(["reminders", "add", "--url", "https://a.b", "--notes", "n", "--at", "none", "--list", "Openspot", "--no-alert", "Read", "it"]) as? RemindersCommand,
            .add(words: "Read it", isDry: false, fields: ReminderFields(url: "https://a.b", notes: "n", at: "none", list: "Openspot", isAlerted: false)))
        XCTAssertEqual(parsed(["reminders", "remove", "reminder:9C41"]) as? RemindersCommand, .remove(id: "reminder:9C41"))
        XCTAssertEqual(parsed(["reminders", "move", "reminder:9C41", "--no-alert", "in", "1", "hour"]) as? RemindersCommand, .move(id: "reminder:9C41", words: "in 1 hour", isDry: false, isAlerted: false))
    }

    func testACallThatOnlyReadsRunsInARead() {
        XCTAssertEqual(parsed(["clipboard", "read"], spot: "tools", reason: "openspot.panel.open") as? ClipboardCommand, .read(within: nil))
        XCTAssertEqual(parsed(["window", "frame"], spot: "tools", reason: "openspot.panel.open") as? WindowCommand, .frame)
        XCTAssertEqual(parsed(["setting", "set", "folder", "/tmp"], spot: "tools", reason: "openspot.panel.open") as? SettingCommand, .set(spot: "tools", key: "folder", value: "/tmp"))
        XCTAssertEqual(parsed(["screen", "sources"], reason: "panel") as? ScreenCommand, .sources)
        XCTAssertEqual(parsed(["screen", "record", "status"], reason: "timer") as? ScreenCommand, .recordStatus)
        XCTAssertEqual(parsed(["calendar", "events"], reason: "panel") as? CalendarCommand, .events(days: 1, hidden: [], isAll: false))
        XCTAssertEqual(parsed(["calendar", "calendars"], reason: "panel") as? CalendarCommand, .calendars)
        XCTAssertEqual(parsed(["reminders", "due"], reason: "panel") as? RemindersCommand, .due(days: 1, hidden: []))
        XCTAssertEqual(parsed(["reminders", "lists"], reason: "panel") as? RemindersCommand, .lists)
        XCTAssertEqual(parsed(["reminders", "in", "Openspot"], reason: "panel") as? RemindersCommand, .open(list: "Openspot"))
        XCTAssertEqual(parsed(["calendar", "add", "--dry-run", "Lunch tomorrow"], reason: "search") as? CalendarCommand, .add(words: "Lunch tomorrow", isDry: true))
        XCTAssertEqual(parsed(["reminders", "add", "--dry-run", "Call", "mom"], reason: "search") as? RemindersCommand, .add(words: "Call mom", isDry: true))
    }

    func testACallThatChangesTheMacOrThePlacesOfTheAppIsRefusedInARead() {
        let refusals: [(arguments: [String], spot: String?, reason: String, act: String)] = [
            (["window", "move", "0 0 1 1"], "tools", "openspot.panel.open", "`openspot window move` moves a window"),
            (["clipboard", "copy", "hi"], "tools", "openspot.panel.open", "`openspot clipboard copy` changes the clipboard"),
            (["clipboard", "paste"], "tools", "openspot.panel.open", "`openspot clipboard paste` types in the front app"),
            (["spot", "open", "notes", "--select"], "tools", "openspot.panel.open", "`openspot spot open` opens the panel"),
            (["spot", "delete", "notes"], "tools", "openspot.panel.open", "`openspot spot delete` changes your spots folder"),
            (["setting", "set", "key.go", "ctrl+k"], "tools", "openspot.panel.open", "`openspot setting set key.go` sets a key of your Mac"),
            (["setting", "set", "float", "shake"], "tools", "openspot.panel.open", "`openspot setting set float` sets a key of your Mac"),
            (["setting", "set", "--spot", "openspot", "panel-key", "ctrl+space"], "tools", "openspot.panel.open", "`openspot setting set --spot openspot panel-key` sets a key of your Mac"),
            (["setting", "set", "--spot", "openspot", "fix-key", "ctrl+f"], "tools", "openspot.panel.open", "`openspot setting set --spot openspot fix-key` sets a key of your Mac"),
            (["setting", "set", "menubar", "true"], "tools", "openspot.panel.open", "`openspot setting set menubar` changes the menu bar"),
            (["folder", "pick"], nil, "sheet", "`openspot folder pick` waits for the person"),
            (["color", "pick"], nil, "panel", "`openspot color pick` waits for the person"),
            (["screen", "shot", "display"], nil, "panel", "`openspot screen shot` captures the screen"),
            (["screen", "record", "start"], nil, "timer", "`openspot screen record start` captures the screen"),
            (["screen", "record", "stop"], nil, "timer", "`openspot screen record stop` captures the screen"),
            (["reminders", "done", "reminder:9C41"], nil, "panel", "`openspot reminders done` changes your reminders"),
            (["calendar", "add", "Lunch"], nil, "search", "`openspot calendar add` changes your calendars"),
            (["reminders", "add", "Call mom"], nil, "search", "`openspot reminders add` changes your reminders"),
            (["calendar", "show", "reminder:9C41"], nil, "panel", "`openspot calendar show` opens Calendar"),
            (["reminders", "show", "reminder:9C41"], nil, "panel", "`openspot reminders show` opens Reminders"),
        ]
        for (arguments, spot, reason, act) in refusals {
            let refusal = CallFault.refused("\(act), so it cannot run in a show. Run it from a pick or an action.")
            XCTAssertEqual(parsed(arguments, spot: spot, reason: reason) as? CallFault, refusal, arguments.joined(separator: " "))
            XCTAssertNotEqual(parsed(arguments, spot: spot) as? CallFault, refusal, arguments.joined(separator: " "))
        }
    }

    func testAnUnknownCallAsksForHelp() {
        let unknown: [[String]] = [
            ["paint"], ["color", "mix"], ["translate", "text", "--to"],
            ["helper"], ["helper", "glyphs", "big", "19.2", "/tmp/book"], ["helper", "glyphs", "24"],
            ["timeline", "list", "--limit", "0"], ["timeline", "list", "--text", "cafe"],
            ["store", "get", "timer", "--replace", "--keep-both"], ["store", "revert"],
            ["account", "open"], ["account", "sync"], ["account", "check", "4", "13"],
            ["emoji", "list", "--tone", "blue"], ["emoji", "list", "--tone"], ["symbols", "--tone", "dark"],
            ["render"], ["render", "card", "huge", "a.png"], ["render", "spot", "weather", "--card", "huge", "a.png"],
            ["spot", "new", "Weather", "--from", "tree"], ["spot", "open", "weather", "--all"],
            ["spot", "stats", "weather"], ["spot", "stats", "--days", "0"], ["spot", "stats", "--json", "--json"],
            ["spot", "stats", "--by", "day"], ["spot", "stats", "--json", "--openmetrics"],
            ["clipboard", "copy", "--text", "a", "b.txt"],
            ["window", "move", "0", "25", "720"], ["window", "move", "0", "25", "wide", "900"], ["window", "move", "0", "25", "0", "900"],
            ["window", "move", "0", "0", "1/0", "1"], ["window", "move", "0", "0", "50%%", "1"],
            ["screen"], ["screen", "shot", "mic"], ["screen", "sources", "all"],
            ["screen", "record"], ["screen", "record", "start", "mic", "mic"], ["screen", "record", "stop", "now"],
            ["calendar"], ["calendar", "events", "--days", "0"], ["calendar", "events", "--days"], ["calendar", "events", "today"],
            ["calendar", "events", "--calendar", "A8E2"], ["calendar", "calendars", "all"], ["calendar", "add", "--dry-run"],
            ["calendar", "show"], ["calendar", "show", "a", "b"],
            ["reminders", "done"], ["reminders", "done", "reminder:9C41", "maybe"], ["reminders", "due", "--list", "7D10"],
            ["reminders", "add"], ["reminders", "show", "a", "b"],
        ]
        for arguments in unknown {
            XCTAssertEqual(parsed(arguments) as? CallFault, .unknown(arguments), arguments.joined(separator: " "))
        }
    }

    func testAScriptFindsTheCommandOnItsPath() {
        let environment = ScriptProcess.environment(base: ["PATH": "/usr/bin", "HOME": "/h"], app: "/A/Openspot.app/Contents/MacOS/Openspot")

        XCTAssertEqual(environment["PATH"]?.hasPrefix("/A/Openspot.app/Contents/Helpers:/usr/bin:"), true)
        XCTAssertEqual(environment["HOME"], "/h")
        XCTAssertEqual(environment["OPENSPOT_PROTOCOL"], "1.0")
    }
}
