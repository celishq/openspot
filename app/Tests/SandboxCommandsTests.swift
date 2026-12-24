import XCTest
@testable import OpenspotCore

@MainActor
final class SandboxCommandsTests: SpotRunsCase {
    private var home: URL!

    override var environment: [String: String] {
        super.environment.merging(home.map { ["HOME": $0.path] } ?? [:]) { _, new in new }
    }

    override func setUp() async throws {
        let place = try XCTUnwrap(ProcessInfo.processInfo.environment["HOME"], "the test scheme gives a private home")
        home = URL(fileURLWithPath: place, isDirectory: true).appendingPathComponent("commands-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        try await super.setUp()
    }

    override func tearDown() async throws {
        try await super.tearDown()
        try? FileManager.default.removeItem(at: home)
    }

    private func answer() async throws -> String {
        let run = try sheet()
        runs.panelOpened()
        run.open {}
        try await wait("the read") { run.reading.value?.title.isEmpty == false }
        return run.reading.value?.title ?? ""
    }

    private func calls(uses: String, _ body: String) async throws -> String {
        let resources = folder.appendingPathComponent("app/Contents/Resources", isDirectory: true)
        let bin = folder.appendingPathComponent("bin", isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(atPath: home.path + "/Documents", withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("app/Shell/SandboxCommands"), to: resources.appendingPathComponent("SandboxCommands"))
        try "#!/bin/sh\nprintf '%s;' \"$*\"\n[ \"$*\" != 'clipboard copy' ] || cat\n".writeScript(to: bin.appendingPathComponent("openspot"))
        let given = ["OPENSPOT_SH": resources.appendingPathComponent("openspot.sh").path, "PATH": "\(bin.path):/usr/bin:/bin"]
        runs = runs(environment: environment.merging(given) { _, new in new })
        try script(toml: "uses = { \(uses) }", """
        said=$({ \(body); } 2>&1 | tr '\\n' ' ')
        printf 'text=t\\nvalue=%s\\n' "${said:-none}"
        """)
        return try await answer()
    }

    func testOpenspotOpensAFolderOfYourHomeForASpotThatCannotReadIt() async throws {
        let said = try await calls(uses: "network = ''", "open \"$HOME/Documents\"; open -R \"$HOME/Documents\"")

        XCTAssertEqual(said, "open \(home.path)/Documents;open --reveal \(home.path)/Documents;")
    }

    func testASpotThatNamesNoUseHasItsFolderOpenedByOpenspotToo() async throws {
        let said = try await calls(uses: "", "open \"$HOME/Documents\"")

        XCTAssertEqual(said, "open \(home.path)/Documents;")
    }

    func testALinkGoesThroughOpenspotAlsoWhereTheSandboxLetsItOpen() async throws {
        let said = try await calls(uses: "network = ''", "open 'https://a.com/?b=c d'; open mailto:a@b.co; open shortcuts://run")

        XCTAssertEqual(said, "open https://a.com/?b=c d;open mailto:a@b.co;open shortcuts://run;")
    }

    func testAFlagOfTheMacCommandReachesItWhereTheSandboxLetsItOpen() async throws {
        let open = try await calls(uses: "network = ''", "open -g -a NoSuchAppOfOpenspot")

        XCTAssertTrue(open.contains("Unable to find application"), open)
    }

    func testPbcopyAndPbpasteReachTheClipboardThroughOpenspot() async throws {
        let said = try await calls(uses: "", "printf a | pbcopy; printf ';'; pbpaste; pbpaste -pboard find || printf 'code %s' $?")

        XCTAssertEqual(said, "clipboard copy;a;clipboard read;pbpaste takes no -pboard in a spot. Call pbpaste alone, which prints the text on the clipboard. code 2")
    }

    func testTheOpenOfASpotTakesTheWordsOfTheMacCommand() async throws {
        let tools = folder.appendingPathComponent("tools")
        try "#!/bin/sh\nprintf '%s\\n' \"$@\" > '\(folder.path)/words'\n".writeScript(to: tools.appendingPathComponent("openspot"))
        let open = Repo.root.appendingPathComponent("app/Shell/SandboxCommands/open")
        let environment = ["PATH": "\(tools.path):/usr/bin:/bin"]

        let shown = try open.run(["-R", "/tmp/a b.txt"], environment: environment, input: "")
        XCTAssertEqual(shown.code, 0, shown.errors)
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("words"), encoding: .utf8), "open\n--reveal\n/tmp/a b.txt\n")

        let link = try open.run(["https://a.com/?b=c d"], environment: environment, input: "")
        XCTAssertEqual(link.code, 0, link.errors)
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("words"), encoding: .utf8), "open\nhttps://a.com/?b=c d\n")

        let app = try open.run(["-a", "Safari"], environment: environment, input: "")
        XCTAssertEqual(app.code, 2)
        XCTAssertTrue(app.errors.contains("Add open to its uses"), app.errors)
    }
}
