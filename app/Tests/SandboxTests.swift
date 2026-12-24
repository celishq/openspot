import XCTest
@testable import OpenspotCore

@MainActor
final class SandboxTests: SpotRunsCase {
    private var outside: URL!
    private var listener: Int32 = -1
    private var port: UInt16 = 0

    private var home: String {
        (ProcessInfo.processInfo.environment["HOME"] ?? "/tmp") + "/sb-" + folder.lastPathComponent
    }

    override var environment: [String: String] {
        super.environment.merging(["HOME": home]) { _, new in new }
    }

    override func setUp() async throws {
        try await super.setUp()
        let home = try XCTUnwrap(ProcessInfo.processInfo.environment["HOME"], "the test scheme gives a private home")
        outside = URL(fileURLWithPath: home, isDirectory: true).appendingPathComponent("careful-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(atPath: self.home, withIntermediateDirectories: true)
        listener = socket(AF_INET, SOCK_STREAM, 0)
        var address = sockaddr_in(sin_len: UInt8(MemoryLayout<sockaddr_in>.size), sin_family: sa_family_t(AF_INET), sin_port: 0, sin_addr: in_addr(s_addr: inet_addr("127.0.0.1")), sin_zero: (0, 0, 0, 0, 0, 0, 0, 0))
        var size = socklen_t(MemoryLayout<sockaddr_in>.size)
        withUnsafeMutablePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                _ = Darwin.bind(listener, $0, size)
                _ = Darwin.listen(listener, 8)
                _ = getsockname(listener, $0, &size)
            }
        }
        port = UInt16(bigEndian: address.sin_port)
    }

    override func tearDown() async throws {
        close(listener)
        try? FileManager.default.removeItem(at: outside)
        try? FileManager.default.removeItem(atPath: home)
        try await super.tearDown()
    }

    private func trying(uses: String = "", files: String = "") throws -> SpotRun {
        try script(toml: "files = [\(files)]\nuses = { \(uses.split(separator: ",").map { "\($0) = ''" }.joined(separator: ", ")) }", """
        r=
        echo a > "$OPENSPOT_DATA/kept" 2>/dev/null && r="${r}data "
        echo a > "${TMPDIR:-/tmp}/careful-$$" 2>/dev/null && r="${r}temp " && rm -f "${TMPDIR:-/tmp}/careful-$$"
        echo a > '\(outside.path)/written' 2>/dev/null && r="${r}files "
        /usr/bin/nc -z -w 2 127.0.0.1 \(port) >/dev/null 2>&1 && r="${r}network "
        echo a > "$(getconf DARWIN_USER_CACHE_DIR)careful-$$" 2>/dev/null && r="${r}cache " && rm -f "$(getconf DARWIN_USER_CACHE_DIR)careful-$$"
        mkdir -p "$HOME/Desktop" && echo a > "$HOME/Desktop/careful-$$" 2>/dev/null && r="${r}screenshots " && rm -f "$HOME/Desktop/careful-$$"
        head -c 1 /etc/hosts >/dev/null && r="${r}read"
        printf 'text=t\\nvalue=%s\\n' "$r"
        """)
        return try sheet()
    }

    private func result(of run: SpotRun) async throws -> String {
        runs.panelOpened()
        run.open {}
        try await wait("the read") { run.reading.value?.title.isEmpty == false }
        return run.reading.value?.title ?? ""
    }

    func testASpotWithNoUsesWritesOnlyToItsDataAndTheTempFolderAndReachesNoNetwork() async throws {
        let result = try await result(of: trying())

        XCTAssertEqual(result, "data temp cache read")
        XCTAssertFalse(FileManager.default.fileExists(atPath: outside.appendingPathComponent("written").path))
    }

    func testASpotHasWhatItsUsesNameAndWritesAnywhereWithTheHomeInFiles() async throws {
        let result = try await result(of: trying(uses: "network", files: "'~'"))

        XCTAssertEqual(result, "data temp files network cache screenshots read")
    }

    func testASpotThatNamesFullAccessRunsOutsideTheSandbox() async throws {
        let result = try await result(of: trying(uses: "full-access"))

        XCTAssertEqual(result, "data temp files network cache screenshots read")
    }

    func testAScreenSpotWritesToTheFolderOfScreenshots() async throws {
        let result = try await result(of: trying(uses: "screen"))

        XCTAssertEqual(result, "data temp cache screenshots read")
    }

    private func doors(uses: String = "") throws -> SpotRun {
        let other = folder.appendingPathComponent("data/other", isDirectory: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        try "kept".write(to: other.appendingPathComponent("secret"), atomically: true, encoding: .utf8)
        let temp = ScriptProcess.tempFolder(base: environment, dataName: "other")
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        try "kept".write(to: temp.appendingPathComponent("secret"), atomically: true, encoding: .utf8)
        try script(toml: "uses = { \(uses.split(separator: ",").map { "\($0) = ''" }.joined(separator: ", ")) }", """
        r=
        echo | /usr/bin/nc -U -w 1 /private/var/run/mDNSResponder >/dev/null 2>&1 && r="${r}dns "
        /usr/bin/open -g -a NoSuchAppOfOpenspot >/dev/null 2>&1; [ $? -ne 126 ] && r="${r}open "
        pbpaste -pboard ruler >/dev/null 2>&1 && r="${r}clipboard "
        cat "$(dirname "$OPENSPOT_DATA")/other/secret" >/dev/null 2>&1 && r="${r}data "
        cat "$(dirname "$TMPDIR")/other/secret" >/dev/null 2>&1 && r="${r}temp "
        case "$TMPDIR" in */script|*/script/) r="${r}own" ;; esac
        printf 'text=t\\nvalue=%s\\n' "${r:-none}"
        """)
        return try sheet()
    }

    func testASpotThatReadsNothingOpensButLooksUpNoNameAndReachesNoOtherSpotsFolders() async throws {
        let result = try await result(of: doors())

        XCTAssertEqual(result, "open own")
    }

    func testASpotThatReadsYourThingsOpensNothingByItself() async throws {
        let result = try await result(of: doors(uses: "calendar"))

        XCTAssertEqual(result, "own")
    }

    func testASpotThatReadsYourThingsAndNamesOpenOpens() async throws {
        let result = try await result(of: doors(uses: "calendar,open"))

        XCTAssertEqual(result, "open own")
    }

    func testASpotWithTheNetworkLooksUpNamesAndOpensButStillReachesNoPasteboardOrSharedFolder() async throws {
        let result = try await result(of: doors(uses: "network"))

        XCTAssertEqual(result, "dns open own")
    }

    func testASpotWithTheBrowserUseOpensButLooksUpNoName() async throws {
        let result = try await result(of: doors(uses: "browser"))

        XCTAssertEqual(result, "open own")
    }

    func testAFullAccessSpotReachesEveryDoor() async throws {
        let result = try await result(of: doors(uses: "full-access"))

        XCTAssertEqual(result, "dns open clipboard data temp own")
    }

    private static let door = Task { try await buildDoor() }

    private static func buildDoor() async throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-door-\(UUID().uuidString)/door.spot", isDirectory: true)
        let app = folder.appendingPathComponent("Door.app/Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: app.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
        try "main = 'door'\nbuild = 'swiftc main.swift -o door && cp door Door.app/Contents/MacOS/Door'\ntitle = 'Door'\n".write(to: folder.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        try """
        <?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>openspot.test.door</string><key>CFBundleExecutable</key><string>Door</string><key>CFBundlePackageType</key><string>APPL</string><key>LSBackgroundOnly</key><true/></dict></plist>
        """.write(to: app.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)
        try """
        import AppKit
        guard Bundle.main.bundleIdentifier != "openspot.test.door" else { exit(0) }
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        application.finishLaunching()
        var words = NSRunningApplication(processIdentifier: getpid()) == nil ? "" : "registered "
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.addsToRecentItems = false
        let door = URL(fileURLWithPath: CommandLine.arguments[1])
        NSWorkspace.shared.openApplication(at: door, configuration: configuration) { _, error in
            if error == nil { words += "opened " }
            if LSOpenCFURLRef(door as CFURL, nil) == noErr { words += "opened-by-url " }
            print(words.isEmpty ? "none" : words)
            exit(0)
        }
        application.run()
        """.write(to: folder.appendingPathComponent("main.swift"), atomically: true, encoding: .utf8)
        guard let build = SpotBuild(folder: folder) else { throw SpotError.fault("The door names no build.") }
        try await build.run()
        return folder
    }

    private func appDoors(uses: String = "") async throws -> String {
        let door = try await Self.door.value
        try script(toml: "uses = { \(uses.split(separator: ",").map { "\($0) = ''" }.joined(separator: ", ")) }", """
        printf 'text=t\\nvalue=%s\\n' "$('\(door.path)/door' '\(door.path)/Door.app' 2>/dev/null)"
        """)
        return try await result(of: sheet())
    }

    func testASpotThatReadsYourThingsNeitherRegistersAsAnAppNorOpensOne() async throws {
        let result = try await appDoors(uses: "calendar")

        XCTAssertEqual(result, "none")
    }

    func testAReadingSpotWithTheOverlayUseRegistersAsAnAppAndStillOpensNone() async throws {
        let result = try await appDoors(uses: "overlay,calendar")

        XCTAssertEqual(result.trimmingCharacters(in: .whitespaces), "registered")
    }

    func testASpotWithTheNetworkOpensAnAppAndRegistersAsNone() async throws {
        let result = try await appDoors(uses: "network")

        XCTAssertEqual(result.trimmingCharacters(in: .whitespaces), "opened opened-by-url")
    }

    private func vault(uses: String) throws -> SpotRun {
        for place in [".ssh", "Library/Application Support/Exodus", "Library/Application Support/Google/Chrome/Default", "Library/Keychains", "Documents"] {
            let folder = URL(fileURLWithPath: home).appendingPathComponent(place, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try "kept".write(to: folder.appendingPathComponent("secret"), atomically: true, encoding: .utf8)
        }
        try script(toml: "files = ['~']\nuses = { \(uses.split(separator: ",").map { "\($0) = ''" }.joined(separator: ", ")) }", """
        r=
        for place in .ssh 'Library/Application Support/Exodus' 'Library/Application Support/Google/Chrome/Default' Library/Keychains Documents; do
          cat "$HOME/$place/secret" >/dev/null 2>&1 && r="${r}${place##*/} "
          echo a >> "$HOME/$place/secret" 2>/dev/null && r="${r}+ "
        done
        printf 'text=t\\nvalue=%s\\n' "${r:-none}"
        """)
        return try sheet()
    }

    func testASpotThatReadsYourHomeAndSendsStillReadsNoKeyWalletOrBrowserProfile() async throws {
        let result = try await result(of: vault(uses: "network"))

        XCTAssertEqual(result, "Documents + ")
    }

    func testAFullAccessSpotReadsTheVault() async throws {
        let result = try await result(of: vault(uses: "full-access"))

        XCTAssertEqual(result, ".ssh + Exodus + Default + Keychains + Documents + ")
    }

    private func reading(toml: String) throws -> SpotRun {
        for place in ["Documents", "Pictures"] {
            let folder = URL(fileURLWithPath: home).appendingPathComponent(place, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try "kept".write(to: folder.appendingPathComponent("secret"), atomically: true, encoding: .utf8)
        }
        try script(toml: toml, """
        r=
        cat "$HOME/Documents/secret" >/dev/null 2>&1 && r="${r}documents "
        cat "$HOME/Pictures/secret" >/dev/null 2>&1 && r="${r}pictures "
        ls "$HOME/Documents" >/dev/null 2>&1 && r="${r}list "
        head -c 1 /etc/hosts >/dev/null 2>&1 && r="${r}system "
        cat "$0" >/dev/null 2>&1 && r="${r}own"
        printf 'text=t\\nvalue=%s\\n' "${r:-none}"
        """)
        return try sheet()
    }

    func testASpotWithNoFilesReadsNothingOfYoursButItsOwnFolderAndTheSystem() async throws {
        let result = try await result(of: reading(toml: "uses = { network = '' }"))

        XCTAssertEqual(result, "system own")
    }

    func testASpotReadsTheFoldersOfItsFiles() async throws {
        let result = try await result(of: reading(toml: "files = ['\(home)/Documents']"))

        XCTAssertEqual(result, "documents list system own")
    }

    func testASpotReadsTheAppItRunsFromWhenTheAppLivesInYourHome() async throws {
        let resources = URL(fileURLWithPath: home).appendingPathComponent("Applications/Openspot.app/Contents/Resources", isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        try "app=yes\n".write(to: resources.appendingPathComponent("openspot.sh"), atomically: true, encoding: .utf8)
        runs = runs(environment: environment.merging(["OPENSPOT_SH": resources.appendingPathComponent("openspot.sh").path]) { _, new in new })
        try script(toml: "uses = { network = '' }", """
        app=$(cat "$OPENSPOT_SH" 2>/dev/null)
        printf 'text=t\\nvalue=%s\\n' "${app:-app=no}"
        """)

        let result = try await result(of: sheet())

        XCTAssertEqual(result, "app=yes")
    }

    private func calls(uses: String, _ body: String) async throws -> String {
        let resources = folder.appendingPathComponent("app/Contents/Resources", isDirectory: true)
        let bin = folder.appendingPathComponent("bin", isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(atPath: home + "/Documents", withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("app/Shell/spot-bin"), to: resources.appendingPathComponent("spot-bin"))
        try "#!/bin/sh\nprintf '%s;' \"$*\"\n[ \"$*\" != 'clipboard copy' ] || cat\n".writeScript(to: bin.appendingPathComponent("openspot"))
        let given = ["OPENSPOT_SH": resources.appendingPathComponent("openspot.sh").path, "PATH": "\(bin.path):/usr/bin:/bin"]
        runs = runs(environment: environment.merging(given) { _, new in new })
        try script(toml: "uses = { \(uses) }", """
        said=$({ \(body); } 2>&1 | tr '\\n' ' ')
        printf 'text=t\\nvalue=%s\\n' "${said:-none}"
        """)
        return try await result(of: sheet())
    }

    func testOpenspotOpensAFolderOfYourHomeForASpotThatCannotReadIt() async throws {
        let said = try await calls(uses: "network = ''", "open \"$HOME/Documents\"; open -R \"$HOME/Documents\"")

        XCTAssertEqual(said, "open \(home)/Documents;open --reveal \(home)/Documents;")
    }

    func testASpotThatNamesNoUseHasItsFolderOpenedByOpenspotToo() async throws {
        let said = try await calls(uses: "", "open \"$HOME/Documents\"")

        XCTAssertEqual(said, "open \(home)/Documents;")
    }

    func testAFlagOfTheMacCommandReachesItWhereTheSandboxLetsItOpen() async throws {
        let open = try await calls(uses: "network = ''", "open -g -a NoSuchAppOfOpenspot")

        XCTAssertTrue(open.contains("Unable to find application"), open)
    }

    func testPbcopyAndPbpasteReachTheClipboardThroughOpenspot() async throws {
        let said = try await calls(uses: "", "printf a | pbcopy; printf ';'; pbpaste; pbpaste -pboard find || printf 'code %s' $?")

        XCTAssertEqual(said, "clipboard copy;a;clipboard read;pbpaste takes no -pboard in a spot. Call pbpaste alone, which prints the text on the clipboard. code 2")
    }

    func testAFolderPickedInTheSpotsSettingsCountsAsGiven() async throws {
        let result = try await result(of: reading(toml: "[settings]\nkeep = { type = 'file', default = '\(home)/Pictures' }"))

        XCTAssertEqual(result, "pictures system own")
    }

    func testASpotWithListedSitesReachesOnlyThemThroughOpenspot() async throws {
        try script(toml: "[uses.network]\n\"listed.test\" = \"Reads it.\"", """
        listed=$(/usr/bin/curl -s --max-time 20 http://listed.test/)
        other=$(/usr/bin/curl -s --max-time 20 http://other.test/)
        tunnel=$(/usr/bin/curl -s --max-time 20 https://other.test/ 2>&1 >/dev/null; echo $?)
        echo | /usr/bin/nc -U -w 1 /private/var/run/mDNSResponder >/dev/null 2>&1 && dns=dns || dns=nodns
        printf 'text=t\\nvalue=%s|%s|%s|%s\\n' "$listed" "$other" "$tunnel" "$dns"
        """)

        let result = try await result(of: sheet())

        XCTAssertEqual(result, "Openspot cannot reach listed.test.|Openspot keeps this spot from reaching other.test. Add it to [uses.network] in its spot.toml.|56|nodns")
    }

    func testAFolderPickedInTheSpotsSettingsCanBeWritten() async throws {
        try script(toml: "[settings]\nkeep = { type = 'file', default = '\(home)/Pictures' }", """
        mkdir -p "$HOME/Pictures" "$HOME/Movies"
        r=
        echo a > "$HOME/Pictures/w" 2>/dev/null && r="${r}pictures "
        echo a > "$HOME/Movies/w" 2>/dev/null && r="${r}movies"
        printf 'text=t\\nvalue=%s\\n' "${r:-none}"
        """)

        let result = try await result(of: sheet())

        XCTAssertEqual(result, "pictures ")
    }

    func testOpenspotFileReadReadsOnlyWhatTheSpotMayRead() async throws {
        let sheet = try reading(toml: "files = ['\(home)/Documents']")
        let api = try api()

        let inside = try await call(["file", "read", home + "/Documents/secret"], from: sheet.spot, in: api)
        let outside = try await call(["file", "read", home + "/Pictures/secret"], from: sheet.spot, in: api)

        XCTAssertEqual(inside.output, "kept")
        XCTAssertEqual(outside.code, 1)
        XCTAssertEqual(outside.errors, "Openspot keeps Script from reading \(URL(fileURLWithPath: home + "/Pictures/secret").standardizedFileURL.path). Add its folder to `files` in its spot.toml.\n")
    }

    func testAStayingSpotIsSandboxedToo() async throws {
        try script(toml: "stay = true", """
        echo a > '\(outside.path)/written' 2>/dev/null && r=files || r=kept
        while IFS= read -r line; do
          case "$line" in call=*) call=${line#call=} ;; esac
          [ -n "$line" ] || printf 'end=%s\\n\\ntext=t\\nvalue=%s\\n---\\n' "$call" "$r"
        done
        """)

        let result = try await result(of: try sheet())

        XCTAssertEqual(result, "kept")
    }

    func testASpotWithNoUsesListsTheProcessesOfTheMac() async throws {
        try script(toml: "", "printf 'text=t\\nvalue=%s\\n' \"$(/bin/ps -p $$ > /dev/null && echo listed)\"")

        let result = try await result(of: try sheet())

        XCTAssertEqual(result, "listed")
    }

    private func writing() throws -> SpotRun {
        let home = self.home
        try FileManager.default.createDirectory(atPath: home + "/.Trash", withIntermediateDirectories: true)
        for name in ["a", "b"] { try FileManager.default.createDirectory(at: outside.appendingPathComponent(name), withIntermediateDirectories: true) }
        try script(toml: "files = ['\(outside.path)/a']", """
        r=
        echo a > '\(outside.path)/a/w' 2>/dev/null && r="${r}a "
        echo a > '\(outside.path)/b/w' 2>/dev/null && r="${r}b "
        echo a > '\(outside.path)/w' 2>/dev/null && r="${r}outside "
        echo a > "$HOME/.Trash/careful-$$" 2>/dev/null && r="${r}trash" && rm -f "$HOME/.Trash/careful-$$"
        printf 'text=t\\nvalue=%s\\n' "${r:-none}"
        """)
        return try sheet()
    }

    func testASpotWritesToTheFoldersOfItsWritesSettingAndTheTrashAlone() async throws {
        let result = try await result(of: writing())

        XCTAssertEqual(result, "a trash")
    }

    func testThePersonsFoldersTakeThePlaceOfTheDefaultFolders() async throws {
        let sheet = try writing()
        runs.take(settings: [KeptSetting(spot: "script", key: "files", value: outside.appendingPathComponent("b").path)])

        let result = try await result(of: sheet)

        XCTAssertEqual(result, "b trash")
    }

    func testAPersonWhoRemovesEveryFolderLeavesTheSpotNoFolderToWrite() async throws {
        let sheet = try writing()
        runs.take(settings: [KeptSetting(spot: "script", key: "files", value: "")])

        let result = try await result(of: sheet)

        XCTAssertEqual(result, "none")
    }

    func testSpotRunInTerminalWritesToThePersonsFoldersAsTheRunsOfThePanelDo() async throws {
        _ = try writing()
        let api = try api(folders: outside.appendingPathComponent("b").path)

        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: ["spot", "run", "script"], folder: folder.path)))
        let answer = await work()

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertTrue(answer.output.contains("value=b trash\n"), answer.output)
    }

    private func api(folders: String? = nil) throws -> CommandAPI {
        let home = self.home
        let places = AppPlaces.test(["OPENSPOT_CONFIG": folder.path, "OPENSPOT_SPOTS": folder.path, "HOME": home])
        if let folders { _ = try places.config.change { $0.set(setting: "files", of: "script", to: folders) } }
        let api = CommandAPI(mac: Mac(), places: places, app: FakeRunningApp(), runs: runs)
        listen(api)
        return api
    }

    private func call(_ arguments: [String], from spot: Spot, in api: CommandAPI) async throws -> CommandAnswer {
        let request = CommandRequest(arguments: arguments, folder: folder.path, caller: runs.callers.issue(for: spot))
        return try await XCTUnwrap(api.work(for: try XCTUnwrap(api.call(of: request)), request: request))()
    }

    func testASpotCannotChooseTheFoldersItWritesTo() async throws {
        let sheet = try writing()
        let api = try api()

        let answer = try await call(["setting", "set", "files", "/"], from: sheet.spot, in: api)

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "Only you choose the folders that script writes to. Open the Settings of script, and add a folder under its row.\n")
        XCTAssertNil(api.places.config.read().setting("files", of: "script"))
    }

    func testAFolderThatIsNotAFullPathOpensNothing() async throws {
        let sheet = try writing()
        runs.take(settings: [KeptSetting(spot: "script", key: "files", value: ".\n~/x\n")])

        let result = try await result(of: sheet)

        XCTAssertEqual(result, "none")
    }

    func testOpenspotFileWriteReachesTheFoldersASpotWritesTo() async throws {
        let sheet = try writing()
        let api = try api()
        let listed = outside.appendingPathComponent("a/n.txt").standardizedFileURL.path
        let other = outside.appendingPathComponent("b/n.txt").standardizedFileURL.path

        let inside = try await call(["file", "write", listed], from: sheet.spot, in: api)
        let outside = try await call(["file", "write", other], from: sheet.spot, in: api)

        XCTAssertEqual(inside.code, 0, inside.errors)
        XCTAssertEqual(outside.code, 1)
    }

    func testTheSandboxLeavesAppleEventsToTheSpot() {
        let words = Sandbox(uses: []).words(data: "/d", temp: "/t", home: "/h")

        XCTAssertFalse(words.contains { $0.contains("appleevent") })
    }

    func testOnlyASpotWithTheBluetoothUseReachesTheBluetoothServiceOfTheMac() {
        let closed = Sandbox(uses: []).words(data: "/d", temp: "/t", home: "/h")
        let open = Sandbox(uses: [.bluetooth]).words(data: "/d", temp: "/t", home: "/h")

        XCTAssertTrue(closed.contains { $0.contains("(deny mach-lookup (global-name \"com.apple.server.bluetooth.le.att.xpc\")") })
        XCTAssertFalse(open.contains { $0.contains("bluetooth") })
    }

    func testTheHelperProcessOfAnInlineSpotIsSandboxedToo() async throws {
        let bin = folder.appendingPathComponent("bin", isDirectory: true)
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        try "#!/bin/sh\necho a > '\(outside.path)/written' 2>/dev/null && echo files || echo kept\n".writeScript(to: bin.appendingPathComponent("openspot"))
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        runs.quit()
        runs = runs(environment: ProcessInfo.processInfo.environment.merging(["PATH": "\(bin.path):\(path)"]) { _, new in new })
        let script = folder.spotFile("script", extension: "js")
        try FileManager.default.createDirectory(at: script.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "export default { async show(_, env) { return `text=t\\nvalue=${(await env.version()).trim()}\\n` } }\n"
            .writeInline(to: script, toml: "")
        let sheet = try sheet()

        let result = try await result(of: sheet)

        XCTAssertEqual(result, "kept")
    }

    func testTheCommandOfAnAppInTheHomeFolderReadsItsOwnInfoSoItReachesThatApp() {
        let helpers = "/h/Developer/Openspot Nightly.app/Contents/Helpers"

        let words = Sandbox(uses: []).words(data: "/d", temp: "/t", home: "/h", programs: [helpers, "/usr/bin"])

        XCTAssertTrue(words.contains { $0.hasSuffix("=/h/Developer/Openspot Nightly.app/Contents/Info.plist") }, words.joined(separator: " "))
    }

    func testTheHelperProcessOfAnInlineSpotWritesTheFoldersItsSpotMay() async throws {
        let bin = folder.appendingPathComponent("bin", isDirectory: true)
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        try "#!/bin/sh\necho a > '\(outside.path)/written' 2>/dev/null && echo files || echo kept\n".writeScript(to: bin.appendingPathComponent("openspot"))
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        runs.quit()
        runs = runs(environment: ProcessInfo.processInfo.environment.merging(["PATH": "\(bin.path):\(path)"]) { _, new in new })
        let script = folder.spotFile("script", extension: "js")
        try FileManager.default.createDirectory(at: script.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "export default { async show(_, env) { return `text=t\\nvalue=${(await env.version()).trim()}\\n` } }\n"
            .writeInline(to: script, toml: "files = ['\(outside.path)']")
        let sheet = try sheet()

        let result = try await result(of: sheet)

        XCTAssertEqual(result, "files")
    }
}
