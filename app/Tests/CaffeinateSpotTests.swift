import XCTest
@testable import OpenspotCore

@MainActor
final class CaffeinateSpotTests: XCTestCase {
    private var folder: URL!
    private var runs: SpotRuns!
    private var environment: [String: String] = [:]

    override func setUp() async throws {
        folder = try temporaryFolder()
        let f = folder.path
        try fake("caffeinate", """
            echo "$$ $*" >> '\(f)/awake'
            [ -f '\(f)/short' ] && exec /bin/sleep 0.3
            exec /bin/sleep 600
            """)
        try fake("openspot", """
            case "$1 $2" in
              'toast '*) shift; printf '%s\\n' "$*" >> '\(f)/toasts' ;;
              'setting get') cat "\(f)/setting.$3" 2>/dev/null ;;
              'setting set') printf %s "$4" > "\(f)/setting.$3" ;;
              'power lid-closed')
                if [ -f '\(f)/deny' ]; then
                  echo '\(Self.approval)' >&2
                  exit 1
                fi
                echo "$$ on" >> '\(f)/lid'
                trap 'kill $! 2>/dev/null; echo "$$ off" >> "\(f)/lid"; exit 0' TERM
                echo on
                /bin/sleep 600 &
                wait
                ;;
            esac
            """)
        try fake("ioreg", """
            [ -f '\(f)/desk' ] || echo '  | "AppleClamshellState" = No'
            """)
        environment = ["PATH": "\(folder.appendingPathComponent("tools").path):/usr/bin:/bin", "HOME": f, "TMPDIR": f + "/"]
        runs = SpotRuns(environment: environment, stopPause: 0.2)
    }

    private func fake(_ name: String, _ body: String) throws {
        try "#!/bin/sh\n\(body)\n".writeScript(to: folder.appendingPathComponent("tools").appendingPathComponent(name))
    }

    private func touch(_ name: String) {
        FileManager.default.createFile(atPath: folder.appendingPathComponent(name).path, contents: Data())
    }

    private func lidClosed() -> String? {
        try? String(contentsOf: folder.appendingPathComponent("setting.lid-closed"), encoding: .utf8)
    }

    private func keepLidClosed() throws {
        try "true".write(to: folder.appendingPathComponent("setting.lid-closed"), atomically: true, encoding: .utf8)
    }

    private func lidRow(in sheet: SpotRun) -> SpotItem? {
        row("lid", in: sheet)
    }

    private func row(_ run: String, in sheet: SpotRun) -> SpotItem? {
        sheet.list.all.first { $0.run == run }
    }

    private func setting(_ key: String) -> String? {
        try? String(contentsOf: folder.appendingPathComponent("setting.\(key)"), encoding: .utf8)
    }

    private static let approval = "Openspot needs your approval for its power helper. Turn on Openspot in Login Items & Extensions, then try again."

    private func lidHolders() -> [pid_t] {
        lines("lid").filter { $0.hasSuffix(" on") }.compactMap { $0.split(separator: " ").first.flatMap { pid_t($0) } }
    }

    private func lidIsHeld() -> Bool {
        lidHolders().contains { kill($0, 0) == 0 }
    }

    private func lidIsLetGo() -> Bool {
        !lidHolders().isEmpty && !lidIsHeld()
    }

    override func tearDown() async throws {
        runs.quit()
        for pid in awake() + lidHolders() { kill(pid, SIGKILL) }
    }

    private func spot() throws -> Spot {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try XCTUnwrap(try SpotsFolder(url: root.appendingPathComponent("spots")).scan().spots.first { $0.id == "caffeinate" })
    }

    private func lines(_ name: String) -> [String] {
        let text = (try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)) ?? ""
        return text.split(separator: "\n").map(String.init)
    }

    private func sheet() throws -> SpotRun {
        let spot = try spot()
        let sheet = runs.sheet(for: spot)
        runs.panelOpened()
        sheet.open {}
        return sheet
    }

    private func caffeinates() -> [(pid: pid_t, flags: String)] {
        lines("awake").compactMap { line in
            let words = line.split(separator: " ")
            return words.first.flatMap { pid_t($0) }.map { ($0, words.dropFirst().joined(separator: " ")) }
        }
    }

    private func awake() -> [pid_t] {
        caffeinates().map(\.pid)
    }

    private func flags() -> [String] {
        caffeinates().map(\.flags)
    }

    private func running() -> [pid_t] {
        awake().filter { kill($0, 0) == 0 }
    }

    private func pick(_ run: String, in sheet: SpotRun) async throws {
        try await wait("the row \(run)") { sheet.list.all.contains { $0.run == run } }
        sheet.pick(try XCTUnwrap(sheet.list.all.first { $0.run == run }))
    }

    func testItsSwitchesAreSettingsOfTheirDefaultsBeforeAnyIsKept() throws {
        let settings = try spot().settings

        XCTAssertEqual(settings.map(\.id), ["display-on", "lid-closed"])
        XCTAssertEqual(settings.map(\.parameter.type), [ValueType(.bool), ValueType(.bool)])
        XCTAssertEqual(settings.map(\.defaultValue), ["true", "false"])
    }

    func testItOffersItsDurationsAsASheetOfRowsAlone() async throws {
        let sheet = try sheet()

        try await wait("the rows") { !sheet.list.all.isEmpty }

        XCTAssertEqual(sheet.shownState.subtitle, "Keep the Mac awake")
        XCTAssertEqual(sheet.list.all.map(\.run), ["1800", "7200", "0", "process", "display", "lid"])
        XCTAssertEqual(sheet.list.all.map(\.title), ["30 minutes", "2 hours", "Until turned off", "While a process runs…", "Keep the display on", "Work with the lid closed"])
        XCTAssertEqual(sheet.list.all.suffix(2).map(\.pin), [.bottom, .bottom])
        XCTAssertEqual(sheet.list.all.suffix(2).map(\.isOn), [true, false])
        XCTAssertEqual(sheet.list.all.suffix(2).map(\.isToggle), [true, true])
        XCTAssertEqual(sheet.list.all.suffix(2).map(\.symbol), ["display", "laptopcomputer"])
    }

    func testAMacWithNoLidHasNoLidRowAndAHoldIgnoresTheKeptLid() async throws {
        touch("desk")
        try keepLidClosed()
        let sheet = try sheet()

        try await wait("the rows") { !sheet.list.all.isEmpty }
        XCTAssertEqual(sheet.list.all.last?.run, "display")

        try await pick("1800", in: sheet)

        try await wait("caffeinate") { self.running().count == 1 }
        XCTAssertEqual(lines("lid"), [])
        XCTAssertTrue(lines("toasts").allSatisfy { !$0.contains("lid") })
    }

    func testTheCardShowsAHoldAsSoonAsItStarts() async throws {
        runs.quit()
        runs = SpotRuns(environment: environment, clock: FakeClock().value, stopPause: 0.2)
        let sheet = try sheet()

        try await pick("0", in: sheet)

        try await wait("the card") { sheet.shownState.subtitle == "Until off" }
    }

    func testTheRunningDurationShowsTheTimeItHasLeft() async throws {
        let sheet = try sheet()

        try await pick("7200", in: sheet)

        try await wait("the time left on the row") { sheet.list.all.first { $0.title == "2 hours" }?.subtitle == "2h 0m left" }
        XCTAssertNil(sheet.list.all.first { $0.title == "30 minutes" }?.subtitle)
    }

    func testItsSearchFieldSaysItTakesMinutes() async throws {
        let sheet = try sheet()
        XCTAssertEqual(SpotsModel.Entry(spot: sheet.spot, run: sheet).searchWord, "caffeinate")

        try await wait("the prompt") { SpotsModel.Entry(spot: sheet.spot, run: sheet).searchWord == "or type minutes" }
    }

    func testTheSearchWordsOfAPageChangeWhenTheNextPageAnswers() async throws {
        let sheet = try sheet()
        try await wait("the prompt") { sheet.list.prompt == "or type minutes" }
        let leaving = SheetPage(run: sheet, rect: .zero, query: "")

        sheet.show(FlowSheet(spot: sheet.spot.id, route: "processes"))

        XCTAssertEqual(sheet.list.prompt, "or type minutes")
        XCTAssertEqual(leaving.fieldWord, "or type minutes")
        try await wait("the words of the process page") { sheet.list.prompt == "processes" }
    }

    func testBackAndForwardShowTheSearchWordsOfThePageAtOnce() async throws {
        let sheet = try sheet()
        let words = { SpotsModel.Entry(spot: sheet.spot, run: sheet).searchWord }
        try await wait("the prompt") { words() == "or type minutes" }
        sheet.show(FlowSheet(spot: sheet.spot.id, route: "processes"))
        try await wait("the words of the process page") { words() == "processes" }

        for (route, expected) in [(nil, "or type minutes"), ("processes", "processes"), (nil, "or type minutes")] as [(String?, String)] {
            sheet.show(FlowSheet(spot: sheet.spot.id, route: route))
            XCTAssertEqual(words(), expected, route ?? "the first sheet")
        }
    }

    func testASearchShowsTheRowsWhoseTitleHoldsIt() async throws {
        let sheet = try sheet()
        try await wait("the rows") { !sheet.list.all.isEmpty }

        sheet.search("hour")

        try await wait("the found row") { sheet.list.shown.map(\.run) == ["7200"] }
    }

    func testATimeThatNoRowHoldsShowsARowThatKeepsTheMacAwakeForIt() async throws {
        let sheet = try sheet()
        try await wait("the rows") { !sheet.list.all.isEmpty }

        sheet.search("45")

        try await wait("the row of the time") { sheet.list.shown.map(\.title) == ["Keep awake for 45 minutes"] }
        sheet.pick(try XCTUnwrap(sheet.list.shown.first))
        try await wait("caffeinate") { self.running().count == 1 }
        XCTAssertEqual(flags(), ["-di -t 2700"])
    }

    func testASearchStartsNoToolButOneAwk() async throws {
        for tool in ["sed", "tr", "grep", "head", "awk"] {
            try fake(tool, "echo \(tool) >> '\(folder.path)/tools.log'\nexec /usr/bin/\(tool) \"$@\"")
        }
        let sheet = try sheet()
        try await wait("the rows") { !sheet.list.all.isEmpty }
        try FileManager.default.removeItem(at: folder.appendingPathComponent("tools.log"))

        sheet.search("45")

        try await wait("the row of the time") { sheet.list.shown.map(\.title) == ["Keep awake for 45 minutes"] }
        XCTAssertEqual(lines("tools.log"), ["awk"])
    }

    func testATimeInHoursAndMinutesShowsItsRow() async throws {
        let sheet = try sheet()
        try await wait("the rows") { !sheet.list.all.isEmpty }

        sheet.search("1h 30m")

        try await wait("the row of the time") { sheet.list.shown.map(\.title) == ["Keep awake for 1h 30m"] }
        XCTAssertEqual(sheet.list.shown.first?.run, "5400")
    }

    func testTextThatIsNoTimeAndNoRowShowsNoRow() async throws {
        let sheet = try sheet()
        try await wait("the rows") { !sheet.list.all.isEmpty }
        sheet.search("45")
        try await wait("the row of the time") { sheet.list.shown.count == 1 }

        sheet.search("banana")

        try await wait("no row") { sheet.list.shown.isEmpty }
    }

    private func runProcesses(repositories: Bool = true, quiet: [String] = [], quietFor: Int = 750, place: String = "openspot") throws {
        let me = getuid()
        try fake("ps", """
            echo "$*" >> '\(folder.path)/ps'
            case "$*" in
              *comm=*4242*) echo /usr/local/bin/claude; exit 0 ;;
              *'tty= -p 4242'*) echo ttys001; exit 0 ;;
              *comm=* | *'tty= -p'*) exit 1 ;;
            esac
            printf '%s\\n' \\
              '   50     1 \(me) ??     3-00:00:00 /Applications/Ghostty.app/Contents/MacOS/ghostty' \\
              '  100    50 \(me) ttys001    02:00:00 -zsh' \\
              ' 4242   100 \(me) ttys001    01:02:03 claude --resume abc' \\
              ' 4300  4242 \(me) ttys001       05:00 /usr/bin/sourcekit-lsp' \\
              '   60     1 \(me) ??     3-00:00:00 /System/Applications/Utilities/Terminal.app/Contents/MacOS/Terminal' \\
              '  190    60     0 ttys002       10:00 login -pfl me /bin/bash' \\
              '  200   190 \(me) ttys002       10:00 -zsh' \\
              ' 7000   200 \(me) ttys002 03-04:05:06 /opt/homebrew/bin/node /very/long/path/to/some/project/scripts/build-and-watch-everything.js --flag' \\
              ' 5151   200 \(me) ttys002       00:42 make verify' \\
              ' 8000     1     0 ttys003       00:10 /usr/sbin/root-tool' \\
              ' 6161     1 \(me) ??     1-00:00:00 /usr/libexec/helper' \\
              ' 6262     1 \(me) ??       02:03:04 /Applications/Xcode.app/Contents/MacOS/Xcode' \\
              ' 6363  6262 \(me) ??       02:03:00 /Applications/Xcode.app/Contents/SharedFrameworks/SourceKit.framework/sourcekitd' \\
              ' 6300     1 \(me) ??       02:00:00 /Applications/Xcode.app/Contents/MacOS/Xcode -second' \\
              ' 6464     1 \(me) ??     1-00:00:00 /Applications/Openspot.app/Contents/MacOS/Openspot' \\
              ' 6666     1 \(me) ??     1-00:00:00 /Applications/Utilities/Sync.app/Contents/MacOS/Sync' \\
              ' 6565     1     0 ??     1-00:00:00 /Applications/Other.app/Contents/MacOS/Other'
            """)
        try fake("lsof", """
            printf 'p4242\\nfcwd\\nn\(folder.path)/work/\(place)\\np5151\\nfcwd\\nn\(folder.path)/work/other/build\\n'
            """)
        let work = folder.appendingPathComponent("work")
        try FileManager.default.createDirectory(at: work.appendingPathComponent(place), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: work.appendingPathComponent("other/build"), withIntermediateDirectories: true)
        if repositories {
            try FileManager.default.createDirectory(at: work.appendingPathComponent("openspot/.git"), withIntermediateDirectories: true)
            try "ref: refs/heads/fix-caffeinate\n".write(to: work.appendingPathComponent("openspot/.git/HEAD"), atomically: true, encoding: .utf8)
            try FileManager.default.createDirectory(at: work.appendingPathComponent("trees/other"), withIntermediateDirectories: true)
            try "ref: refs/heads/feature\n".write(to: work.appendingPathComponent("trees/other/HEAD"), atomically: true, encoding: .utf8)
            try "gitdir: ../trees/other\n".write(to: work.appendingPathComponent("other/.git"), atomically: true, encoding: .utf8)
        }
        try fake("lsappinfo", """
            printf '%s\\n' \\
              ' 1) "Ghostty" ASN:0x0-0x1: (in front) ' \\
              '    bundleID="com.mitchellh.ghostty"' \\
              '    bundle path="/Applications/Ghostty.app"' \\
              '    pid = 50 token=[sess=1 pid=50] type="Foreground" flavor=3' \\
              ' 2) "Terminal" ASN:0x0-0x2: ' \\
              '    bundleID="com.apple.Terminal"' \\
              '    bundle path="/System/Applications/Utilities/Terminal.app"' \\
              '    pid = 60 token=[sess=1 pid=60] type="Foreground" flavor=3' \\
              ' 3) "Helper" ASN:0x0-0x3: ' \\
              '    bundleID="com.example.helper"' \\
              '    bundle path="/Applications/Other.app/Contents/Helper.app"' \\
              '    pid = 6363 token=[sess=1 pid=6363] type="UIElement" flavor=3' \\
              ' 4) "Openspot" ASN:0x0-0x4: ' \\
              '    bundleID="openspot.celis.ai"' \\
              '    bundle path="/Applications/Openspot.app"' \\
              '    pid = 6464 token=[sess=1 pid=6464] type="Foreground" flavor=3' \\
              ' 5) "Xcode" ASN:0x0-0x5: ' \\
              '    bundleID="com.apple.dt.Xcode"' \\
              '    bundle path="/Applications/Xcode.app"' \\
              '    pid = 6262 token=[sess=1 pid=6262] type="Foreground" flavor=3'
            """)
        try fake("stat", """
            format=$2
            shift 2
            for file; do
              case ' \(quiet.joined(separator: " ")) ' in
                *" ${file#/dev/} "*) time=$(( $(/bin/date +%s) - \(quietFor) )) ;;
                *) time=$(/bin/date +%s) ;;
              esac
              if [ "$format" = %m ]; then echo "$time"; else printf 'quiet\\t%s\\t%s\\n' "$file" "$time"; fi
            done
            """)
        try fake("sleep", "exec /bin/sleep 0.05")
    }

    private func processRows(in sheet: SpotRun) async throws -> [SpotItem] {
        try await wait("the process row") { self.row("process", in: sheet) != nil }
        guard case .push(_, let route?, _, _, _)? = try XCTUnwrap(row("process", in: sheet)).move else { throw XCTSkip("the process row opens no page") }
        sheet.show(FlowSheet(spot: sheet.spot.id, route: route))
        try await wait("the processes") { sheet.list.all.contains { $0.run == "pid.6262" } }
        return sheet.list.all.filter { $0.section != "Apps" }
    }

    private func appRows(in sheet: SpotRun) async throws -> [SpotItem] {
        _ = try await processRows(in: sheet)
        return sheet.list.all.filter { $0.section == "Apps" }
    }

    func testTheProcessPageListsEachAppThatRunsWithItsIconAndRunTime() async throws {
        try runProcesses()
        let rows = try await appRows(in: try sheet())

        XCTAssertEqual(rows.map(\.title), ["Ghostty", "Terminal", "Xcode"])
        XCTAssertEqual(rows.map(\.subtitle), ["running 3d 0h", "running 3d 0h", "running 2h 3m"])
        XCTAssertEqual(rows.map(\.iconFile), ["/Applications/Ghostty.app", "/System/Applications/Utilities/Terminal.app", "/Applications/Xcode.app"])
        XCTAssertEqual(rows.map(\.run), ["pid.50", "pid.60", "pid.6262"])
    }

    func testTheProcessPageSearchesItsRowsByTheirCommand() async throws {
        try runProcesses()
        let sheet = try sheet()
        _ = try await processRows(in: sheet)
        sheet.search("resume")

        try await wait("the found row") { sheet.list.shown.map(\.run) == ["pid.4242"] }
    }

    func testTheProcessPageGroupsWhatEachTerminalAppStartedWithItsRunTime() async throws {
        try runProcesses()
        let rows = try await processRows(in: try sheet())

        XCTAssertEqual(rows.map(\.subtitle), ["claude · running 1h 2m", "make · running 42s", "node · running 3d 4h"])
        XCTAssertEqual(rows.map(\.section), ["Ghostty", "Terminal", "Terminal"])
    }

    func testASearchOfTheProcessPageReadsTheProcessesOnlyWhenThePageOpens() async throws {
        try runProcesses()
        let sheet = try sheet()
        _ = try await processRows(in: sheet)

        for text in ["res", "mak"] {
            sheet.search(text)
            try await wait("the answer to \(text)") { !sheet.list.isWaiting }
        }

        XCTAssertEqual(sheet.list.shown.map(\.run), ["pid.5151"])
        XCTAssertEqual(lines("ps").filter { $0.hasPrefix("-A") }.count, 1)
    }

    func testARowIsTitledByItsFolderAndItsBranchAndIsFoundByItsCommand() async throws {
        try runProcesses()
        let rows = try await processRows(in: try sheet())

        XCTAssertEqual(rows.prefix(2).map(\.title), ["openspot · fix-caffeinate", "build · feature"])
        XCTAssertEqual(rows.first?.keywords, ["claude", "resume", "abc"])
    }

    func testARowWhoseTerminalWroteNothingForAMinuteSaysHowLongItIsQuiet() async throws {
        try runProcesses(quiet: ["ttys001"])
        let rows = try await processRows(in: try sheet())

        XCTAssertEqual(rows.map(\.subtitle), ["claude · quiet 12m", "make · running 42s", "node · running 3d 4h"])
    }

    func testARowQuietForMoreThanAnHourSaysItInHoursAndMinutes() async throws {
        try runProcesses(quiet: ["ttys001"], quietFor: 5430)
        let rows = try await processRows(in: try sheet())

        XCTAssertEqual(rows.first?.subtitle, "claude · quiet 1h 30m")
    }

    func testALongNameIsCutBetweenWholeLetters() async throws {
        try runProcesses(repositories: false, place: "a" + String(repeating: "é", count: 30))
        let rows = try await processRows(in: try sheet())

        let title = try XCTUnwrap(rows.first?.title)
        XCTAssertFalse(title.contains("\u{FFFD}"), title)
        XCTAssertTrue(title.hasPrefix("aé"), title)
        XCTAssertTrue(title.contains("…"), title)
    }

    func testAHoldOnAProcessEndsWhenItsTerminalStaysQuietForTenMinutes() async throws {
        try runProcesses(quiet: ["ttys001"])
        let sheet = try sheet()
        _ = try await processRows(in: sheet)

        sheet.pick(try XCTUnwrap(sheet.list.all.first { $0.run == "pid.4242" }))

        try await wait("the toasts") { self.lines("toasts") == ["Caffeinate is on until claude ends", "Caffeinate is off. claude wrote nothing for 10 minutes."] }
        try await wait("the end of caffeinate") { self.running().isEmpty }
    }

    func testARowOutsideARepositoryShowsItsFolderAlone() async throws {
        try runProcesses(repositories: false)
        let rows = try await processRows(in: try sheet())

        XCTAssertEqual(rows.first?.title, "openspot")
    }

    func testARowWithNoFolderIsTitledByItsCommandWithItsStartAndItsEnd() async throws {
        try runProcesses()
        let rows = try await processRows(in: try sheet())

        let detail = try XCTUnwrap(rows.last?.title)
        XCTAssertTrue(detail.hasPrefix("node /very/lo"), detail)
        XCTAssertTrue(detail.hasSuffix(".js --flag"), detail)
        XCTAssertTrue(detail.contains("…"), detail)
        XCTAssertLessThanOrEqual(detail.count, 30, detail)
    }

    func testAPickOfAProcessKeepsTheMacAwakeUntilItEnds() async throws {
        try runProcesses()
        let sheet = try sheet()
        try await wait("the process row") { self.row("process", in: sheet) != nil }
        sheet.show(FlowSheet(spot: sheet.spot.id, route: "processes"))
        try await wait("the processes") { sheet.list.all.contains { $0.run == "pid.6262" } }

        sheet.pick(try XCTUnwrap(sheet.list.all.first))

        try await wait("caffeinate") { self.running().count == 1 }
        XCTAssertEqual(flags(), ["-di -w 4242"])
        try await wait("the toast") { self.lines("toasts").last == "Caffeinate is on until claude ends" }
        try await wait("the card") { sheet.shownState.subtitle == "Until claude ends" }
    }

    func testAPickOfAProcessThatHasEndedKeepsCaffeinateOffAndSaysSo() async throws {
        try runProcesses()
        let sheet = try sheet()
        try await wait("the process row") { self.row("process", in: sheet) != nil }
        sheet.show(FlowSheet(spot: sheet.spot.id, route: "processes"))
        try await wait("the processes") { sheet.list.all.contains { $0.run == "pid.6262" } }

        sheet.pick(try XCTUnwrap(sheet.list.all.first { $0.run == "pid.5151" }))

        try await wait("the toast") { self.lines("toasts").last == "That process has ended. Pick one that still runs." }
        XCTAssertTrue(running().isEmpty)
    }

    func testTheCardOfALidHoldSaysTheLidCanClose() async throws {
        let sheet = try await holdWithTheLid()

        try await wait("the card") { sheet.shownState.subtitle == "Until off · lid closed" }
    }

    func testAPickOfTheDisplayRowTurnsItOffAndKeepsItAsASetting() async throws {
        let sheet = try sheet()

        try await pick("display", in: sheet)

        try await wait("the display row off") { self.row("display", in: sheet)?.isOn == false }
        try await wait("the end of the call") { sheet.calls.isEmpty }
        XCTAssertEqual(setting("display-on"), "false")
        XCTAssertTrue(running().isEmpty)

        try await pick("display", in: sheet)

        try await wait("the display row on") { self.row("display", in: sheet)?.isOn == true }
        XCTAssertEqual(setting("display-on"), "true")
    }

    func testAHoldWithTheDisplayOffLetsTheScreenSleepAndLock() async throws {
        try "false".write(to: folder.appendingPathComponent("setting.display-on"), atomically: true, encoding: .utf8)
        let sheet = try sheet()

        try await pick("1800", in: sheet)

        try await wait("caffeinate") { self.running().count == 1 }
        XCTAssertEqual(flags(), ["-i -t 1800"])
    }

    func testTheDisplayRowDuringAHoldStartsItAgainWithTheTimeLeft() async throws {
        let sheet = try sheet()
        try await pick("7200", in: sheet)
        try await wait("caffeinate") { self.running().count == 1 }

        try await pick("display", in: sheet)

        try await wait("one new caffeinate") { self.awake().count == 2 && self.running().count == 1 }
        try await wait("the one call") { sheet.calls.count == 1 }
        let seconds = try XCTUnwrap(Int(try XCTUnwrap(flags().last?.split(separator: " ").last)))
        XCTAssertEqual(flags().first, "-di -t 7200")
        XCTAssertTrue(flags().last?.hasPrefix("-i -t ") == true)
        XCTAssertTrue((7100...7200).contains(seconds))
        try await wait("the display row off") { self.row("display", in: sheet)?.isOn == false }
    }

    func testAPickOfTheLidRowTurnsItOnAndKeepsItAsASetting() async throws {
        let sheet = try sheet()

        try await pick("lid", in: sheet)

        try await wait("the lid row on") { self.lidRow(in: sheet)?.isOn == true }
        try await wait("the end of the call") { sheet.calls.isEmpty }
        XCTAssertEqual(lidClosed(), "true")
        XCTAssertEqual(lidRow(in: sheet)?.after, .stay)
        XCTAssertTrue(running().isEmpty)

        try await pick("lid", in: sheet)

        try await wait("the lid row off") { self.lidRow(in: sheet)?.isOn == false }
        XCTAssertEqual(lidClosed(), "false")
    }

    func testTheLidRowDuringAHoldStartsItAgainWithTheTimeLeft() async throws {
        let sheet = try sheet()
        try await pick("7200", in: sheet)
        try await wait("caffeinate") { self.running().count == 1 }

        try await pick("lid", in: sheet)

        try await wait("one new caffeinate") { self.awake().count == 2 && self.running().count == 1 }
        try await wait("the one call") { sheet.calls.count == 1 }
        let seconds = try XCTUnwrap(Int(try XCTUnwrap(flags().last?.split(separator: " ").last)))
        XCTAssertEqual(flags().first, "-di -t 7200")
        XCTAssertTrue(flags().last?.hasPrefix("-di -t ") == true)
        XCTAssertTrue((7100...7200).contains(seconds))
        try await wait("the lid held") { self.lidIsHeld() }
        try await wait("the lid row on") { self.lidRow(in: sheet)?.isOn == true }
        XCTAssertEqual(sheet.list.all.first?.run, "off")
        XCTAssertEqual(sheet.list.all.first { $0.title == "2 hours" }?.run.hasPrefix("7200."), true)
    }

    func testAPickKeepsTheMacAwakeInACallThatOutlivesTheSheetAndThePanel() async throws {
        let sheet = try sheet()

        try await pick("1800", in: sheet)
        try await wait("caffeinate") { self.running().count == 1 }
        try await wait("the toast") { self.lines("toasts") == ["Caffeinate is on for 30 minutes"] }
        sheet.close()
        runs.panelClosed()

        try await wait("the time left on the card") { sheet.shownState.subtitle == "30m left" }
        XCTAssertEqual(running().count, 1)
        XCTAssertEqual(sheet.calls.map(\.key), ["call:press\n1800"])
        XCTAssertEqual(sheet.list.all.first?.run, "off")
    }

    private func start(in sheet: SpotRun) async throws -> CommandAction {
        try await wait("the button to start") { sheet.spot.frameActions.contains { $0.id == "start" } }
        let start = try XCTUnwrap(sheet.spot.frameActions.first { $0.id == "start" })
        XCTAssertEqual(start.placeholder, "Minutes, such as 45")
        return start
    }

    func testMinutesFromASlashCommandKeepTheMacAwakeAndShowNothing() async throws {
        let sheet = try sheet()
        let start = try await start(in: sheet)

        let answer = try await sheet.launch(start, search: SearchQuery(text: "45", layouts: []))

        XCTAssertEqual(answer, .done)
        try await wait("caffeinate") { self.running().count == 1 }
        XCTAssertEqual(flags(), ["-di -t 2700"])
        try await wait("the toast") { self.lines("toasts").last == "Caffeinate is on for 45 minutes" }
    }

    func testKeepAwakeForWithNoMinutesAsksWithTheFormOfTheSpot() async throws {
        let sheet = try sheet()
        let start = try await start(in: sheet)

        let answer = try await sheet.launch(start, search: SearchQuery(text: "", layouts: []))

        guard case .form(let form) = answer else { return XCTFail("no form: \(answer)") }
        XCTAssertEqual(form.title, "Keep the Mac awake")
        XCTAssertEqual(form.fields.map(\.label), ["Minutes"])
        XCTAssertTrue(running().isEmpty)
    }

    func testTextThatIsNoNumberShowsAnErrorAndTheDurations() async throws {
        let sheet = try sheet()
        let start = try await start(in: sheet)

        let answer = try await sheet.launch(start, search: SearchQuery(text: "soon", layouts: []))

        XCTAssertEqual(answer, .shown)
        try await wait("the toast") { self.lines("toasts").last == "Caffeinate takes minutes as a number, such as 45." }
        XCTAssertTrue(running().isEmpty)
    }

    func testAPickThatClosesThePanelClosesItOnTheRowsItHad() async throws {
        let sheet = try sheet()
        var rowsAtClose: [[String]] = []
        sheet.onReport = { report in
            if case .done = report { rowsAtClose.append(sheet.list.all.map(\.run)) }
        }
        try await wait("the rows") { sheet.list.all.first?.run == "1800" }
        let before = sheet.list.all.map(\.run)

        sheet.pick(try XCTUnwrap(sheet.list.all.first { $0.run == "0" }), closes: true) { _ in }
        try await wait("the close of the pick") { rowsAtClose.count == 1 }
        runs.panelClosed()
        try await wait("the rows with Turn off") { sheet.list.all.first?.run == "off" }
        runs.panelOpened()
        sheet.open {}
        let awake = sheet.list.all.map(\.run)
        sheet.pick(try XCTUnwrap(sheet.list.all.first { $0.run == "off" }), closes: true) { _ in }
        try await wait("the close of Turn off") { rowsAtClose.count == 2 }

        XCTAssertEqual(rowsAtClose, [before, awake])
    }

    func testTurnOffEndsCaffeinateAndItsCall() async throws {
        let sheet = try sheet()
        try await pick("0", in: sheet)
        try await wait("caffeinate") { self.running().count == 1 }

        try await pick("off", in: sheet)

        try await wait("the end of caffeinate") { self.running().isEmpty }
        try await wait("the end of the calls") { sheet.calls.isEmpty }
        try await wait("the rows without Turn off") { sheet.list.all.first?.run == "1800" }
        XCTAssertEqual(lines("toasts").last, "Caffeinate is off")
        XCTAssertEqual(sheet.shownState.subtitle, "Keep the Mac awake")
    }

    func testAnotherDurationReplacesTheOneThatRuns() async throws {
        let sheet = try sheet()
        try await pick("0", in: sheet)
        try await wait("caffeinate") { self.running().count == 1 }

        try await pick("7200", in: sheet)

        try await wait("one new caffeinate") { self.awake().count == 2 && self.running().count == 1 }
        try await wait("the one call") { sheet.calls.map(\.key) == ["call:press\n7200"] }
        XCTAssertEqual(running(), [awake()[1]])
    }

    func testAPickOfTheDurationThatRunsStartsItAgain() async throws {
        let sheet = try sheet()
        try await pick("7200", in: sheet)
        try await wait("caffeinate") { self.running().count == 1 }
        try await wait("the rows with Turn off") { sheet.list.all.first?.run == "off" }

        sheet.pick(try XCTUnwrap(sheet.list.all.first { $0.title == "2 hours" }))

        try await wait("one new caffeinate") { self.awake().count == 2 && self.running().count == 1 }
        try await wait("the one call") { sheet.calls.count == 1 }
        try await wait("the toast again") { self.lines("toasts") == ["Caffeinate is on for 2 hours", "Caffeinate is on for 2 hours"] }
        XCTAssertEqual(running(), [awake()[1]])
    }

    func testATimeThatEndsByItselfEndsTheCallAndShowsOff() async throws {
        touch("short")
        let sheet = try sheet()

        try await pick("1800", in: sheet)

        try await wait("the end of the call") { !self.awake().isEmpty && sheet.calls.isEmpty }
        try await wait("the rows without Turn off") { sheet.list.all.first?.run == "1800" }
        XCTAssertEqual(sheet.shownState.subtitle, "Keep the Mac awake")
        XCTAssertEqual(running(), [])
    }

    func testAQuitOfOpenspotLeavesNoProcessOfTheSpot() async throws {
        let sheet = try sheet()
        try await pick("0", in: sheet)
        try await wait("caffeinate") { self.running().count == 1 }

        runs.quit()

        try await wait("the end of caffeinate") { self.running().isEmpty }
    }

    func testTheLidRowAsksTheMacForNothingUntilAHold() async throws {
        let sheet = try sheet()

        try await pick("lid", in: sheet)

        try await wait("the lid row on") { self.lidRow(in: sheet)?.isOn == true }
        try await wait("the end of the call") { sheet.calls.isEmpty }
        XCTAssertEqual(lines("lid"), [])
    }

    private func holdWithTheLid() async throws -> SpotRun {
        try keepLidClosed()
        let sheet = try sheet()
        try await pick("0", in: sheet)
        try await wait("the lid held") { self.lidIsHeld() }
        try await wait("caffeinate") { self.running().count == 1 }
        XCTAssertEqual(flags(), ["-di"])
        return sheet
    }

    func testAHoldWithTheLidHoldsItAndTurnOffLetsItGo() async throws {
        let sheet = try await holdWithTheLid()

        try await pick("off", in: sheet)

        try await wait("the lid let go") { self.lidIsLetGo() }
        XCTAssertEqual(lines("lid").last?.hasSuffix(" off"), true)
    }

    func testAQuitOfOpenspotLetsTheLidGo() async throws {
        _ = try await holdWithTheLid()

        runs.quit()

        try await wait("the lid let go") { self.lidIsLetGo() }
    }

    func testATimeThatEndsByItselfLetsTheLidGo() async throws {
        touch("short")

        _ = try await holdWithTheLid()

        try await wait("the lid let go") { self.lidIsLetGo() }
    }

    func testAHoldThatTheMacRefusesKeepsTheScreenOnTurnsTheLidOffAndSaysWhy() async throws {
        touch("deny")
        try keepLidClosed()
        let sheet = try sheet()

        try await pick("1800", in: sheet)

        try await wait("caffeinate") { self.running().count == 1 }
        XCTAssertEqual(flags(), ["-di -t 1800"])
        try await wait("the toast") { self.lines("toasts").last == "Caffeinate is on for 30 minutes, but not with the lid closed. \(Self.approval)" }
        try await wait("the lid row off") { self.lidRow(in: sheet)?.isOn == false }
        XCTAssertEqual(lidClosed(), "false")
    }
}
