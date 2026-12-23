import XCTest
@testable import OpenspotCore

final class GuideTests: XCTestCase {
    private var api: CommandAPI!

    override func setUpWithError() throws {
        let folder = try temporaryFolder()
        let file = folder.appendingPathComponent("DOCS.md")
        try Self.guideBuild.get().write(to: file, atomically: true, encoding: .utf8)
        api = CommandAPI(mac: Mac(guide: file), places: .test(["OPENSPOT_CONFIG": folder.path]))
    }

    private func answer(_ arguments: [String]) async throws -> CommandAnswer {
        try await XCTUnwrap(api.work(for: .test(arguments)))()
    }

    func testEachCommandThatTheBuiltGuidePrintsOpensAPart() throws {
        let guide = Guide(text: try Self.guideBuild.get())
        let regex = try NSRegularExpression(pattern: "\\(`openspot guide ([^`]+)`\\)")
        let addresses = guide.topics.flatMap { topic in
            regex.matches(in: topic.text, range: NSRange(topic.text.startIndex..., in: topic.text)).compactMap { Range($0.range(at: 1), in: topic.text).map { String(topic.text[$0]) } }
        }

        XCTAssertGreaterThan(addresses.count, 100)
        XCTAssertEqual(addresses.filter { guide.topic($0) == nil }, [])
    }

    func testEachPageOfANounIsATopicOfTheGuide() async throws {
        let map = try await answer(["guide"])
        let screen = try await answer(["guide", "screen-capture"])

        XCTAssertTrue(map.output.contains("\nscreen-capture "), map.output)
        XCTAssertTrue(screen.output.hasPrefix("# Screen capture"), screen.output)
        XCTAssertTrue(screen.output.contains("Input Monitoring"), screen.output)
    }

    func testTheHelpOfANounWithNoGuideFilePrintsItsVerbs() async throws {
        let bare = CommandAPI(mac: Mac(guide: nil), places: .test(["OPENSPOT_CONFIG": try temporaryFolder().path]))

        let screen = try await XCTUnwrap(bare.work(for: .test(["help", "screen"])))()

        XCTAssertTrue(screen.output.hasPrefix("Usage: openspot screen <verb>\n\n  sources\n"), screen.output)
        XCTAssertFalse(screen.output.contains("\n#"), screen.output)
    }

    func testTheHelpListsEachNounUnderItsPageOnOneScreen() async throws {
        let help = try await answer(["help"])
        let lines = help.output.split(separator: "\n", omittingEmptySubsequences: false).dropLast()

        XCTAssertTrue(help.output.hasPrefix("Usage: openspot <noun> <verb> [arguments]\n\nWhat your spot shows\n  route "), help.output)
        XCTAssertTrue(help.output.contains("\n  notify      Shows and removes notifications.\n"), help.output)
        XCTAssertTrue(help.output.hasSuffix("\nopenspot help <noun>    Prints the verbs of a noun.\nopenspot guide          Prints the guide to building a spot.\nopenspot help --json    Prints every verb as JSON.\n"), help.output)
        XCTAssertLessThanOrEqual(lines.dropLast().count, 80)
        XCTAssertEqual(lines.filter { $0.count > 80 }, [])
        XCTAssertEqual(CommandNoun.all.filter { !$0.shown.isEmpty && !help.output.contains("\n  \($0.name) ") }.map(\.name), [])
    }

    func testTheHelpOfANounPrintsOneLinePerVerb() async throws {
        let clipboard = try await answer(["help", "clipboard"])
        let flag = try await answer(["clipboard", "--help"])
        let spot = try await answer(["help", "spot"])

        XCTAssertEqual(clipboard.output, """
            Usage: openspot clipboard <verb>

              copy   Copies a file, words or stdin.
              paste  Pastes into the front app.
              read   Prints the text on the clipboard.

            Run `openspot help clipboard <verb>` for one verb.

            """)
        XCTAssertEqual(flag.output, clipboard.output)
        XCTAssertTrue(spot.output.contains("\nBuild and check\n  new "), spot.output)
        XCTAssertTrue(spot.output.contains("\nOther spots and the Store\n  list "), spot.output)
        XCTAssertEqual(spot.output.split(separator: "\n").filter { $0.count > 80 }, [])
    }

    func testTheHelpOfAVerbPrintsItsEntryOfTheGuide() async throws {
        let copy = try await answer(["help", "clipboard", "copy"])
        let flag = try await answer(["clipboard", "copy", "--help"])
        let notify = try await answer(["help", "notify"])
        let run = try await answer(["help", "run"])

        XCTAssertTrue(copy.output.hasPrefix("## clipboard copy\n\n`openspot clipboard copy [file] [--text <words>] [--secret]`\n\nNeeds `clipboard`. Fails in a read. Any spot can run it.\n\nCopies a file, words or stdin.\n\nIt copies the file as Finder does"), copy.output)
        XCTAssertFalse(copy.output.contains("clipboard paste"), copy.output)
        XCTAssertEqual(flag.output, copy.output)
        XCTAssertTrue(run.output.hasPrefix("### run\n\n`openspot run "), run.output)
        XCTAssertTrue(notify.output.hasPrefix("Usage: openspot notify [<verb>]\n\n  notify           Shows a notification.\n  notify --remove  Takes a notification away.\n"), notify.output)
    }

    func testTheHelpOfANounWithAPageNamesThePage() async throws {
        let reminders = try await answer(["help", "reminders"])

        XCTAssertTrue(reminders.output.hasPrefix("Usage: openspot reminders <verb>\n\n  due "), reminders.output)
        XCTAssertTrue(reminders.output.hasSuffix("Run `openspot guide calendar-and-reminders` for its page.\n"), reminders.output)
    }

    func testHelpAsJSONGivesEachVerbItsGistAndPage() async throws {
        let answer = try await answer(["help", "--json"])
        let entries = try JSONSerialization.jsonObject(with: Data(answer.output.utf8)) as? [[String: Any]] ?? []
        let copy = entries.first { $0["command"] as? String == "openspot clipboard copy" }

        XCTAssertEqual(copy?["about"] as? String, "Copies a file, words or stdin.")
        XCTAssertEqual(copy?["group"] as? String, "What people work on")
        XCTAssertEqual(copy?["form"] as? String, "[file] [--text <words>] [--secret]")
    }

    func testTheGuidePrintsAFoldAsItsTextWithNoTagAndNoSummary() {
        let guide = Guide(text: "# Page\n\n<details>\n<summary><code>spot allow</code> — Lets a spot use more.</summary>\n\n### spot allow\n\nLets a spot use more.\n\n</details>\n")

        XCTAssertEqual(guide.text, "# Page\n\n\n### spot allow\n\nLets a spot use more.\n\n")
    }

    func testTheGuidePrintsTheGistOfACommandUnderItsForm() {
        let guide = Guide(text: "# Page\n\n<details>\n<summary><code>file read</code> — Prints a file.</summary>\n\n## file read\n\n`openspot file read <path>`\n\n[Paths](#page/paths) says more.\n\n</details>\n")

        XCTAssertEqual(guide.entry(of: "file read")?.text, "## file read\n\n`openspot file read <path>`\n\nPrints a file.\n\nPaths (`openspot guide page/paths`) says more.\n")
    }

    func testTheGuideIsTheMapThenEachPageWithNoLinkToARepoFile() throws {
        let guideText = try Self.guideBuild.get()
        XCTAssertTrue(guideText.hasPrefix("# How Openspot works"))
        XCTAssertTrue(guideText.contains("\n# Your first spot\n"))
        XCTAssertTrue(guideText.contains("\n# The openspot command\n"))
        XCTAssertFalse(guideText.contains("SPOTS.md") || guideText.contains("](docs/"))
    }

    func testEachTopicOfTheGuideIsAPageOfTheMapOnce() throws {
        let guideText = try Self.guideBuild.get()
        let docs = try [RepoDoc("SPOTS.md")] + RepoDoc.pages() + [RepoDoc("MANUAL.md")] + RepoDoc.pages(of: "MANUAL.md")
        let topics = Guide(text: guideText).topics

        XCTAssertEqual(topics.map(\.title), try docs.map { try XCTUnwrap($0.headings.first) })
        XCTAssertEqual(Set(topics.map(\.slug)).count, topics.count)
        XCTAssertEqual(topics.first { $0.title == "Your first spot" }?.text.hasPrefix("# Your first spot\n"), true)
        XCTAssertEqual(topics.first { $0.title == "Your first spot" }?.text.contains("\n## How it works\n"), true)
    }

    func testTheGuideTeachesNoOldKeyOrCall() throws {
        let guideText = try Self.guideBuild.get()
        for old in ["read=open", "read=click", "live=true", "search=live", "form <action>", "search <text>", "set <id>", "press <id>", "press <word>", "openspot catalog", "while next", "openspot.input", "function read("] {
            XCTAssertFalse(guideText.contains(old), old)
        }
    }

    func testTheGuideAndThePartsTakeTheSameKeys() throws {
        let guideText = try Self.guideBuild.get()
        let page = guideText.components(separatedBy: "\n# Blocks\n").dropFirst().first?.components(separatedBy: "\n# ").first ?? ""
        let sections = page.components(separatedBy: "\n## ").dropFirst()
        let shared = sections.first { $0.hasPrefix("Each kind owns its keys") } ?? ""
        for key in BlockKind.sharedKeys {
            XCTAssertTrue(shared.contains("| `\(key)`"), key)
        }
        let kinds = shared.split(separator: "\n").filter { $0.hasPrefix("| [`") }
        XCTAssertEqual(kinds.count, 8)
        for row in kinds {
            let kind = String(row.split(separator: "`")[1])
            let anchor = String(row.split(separator: "#")[1].prefix { $0 != ")" }.split(separator: "/").last ?? "")
            let section = sections.first { $0.lowercased().hasPrefix(anchor) } ?? ""
            let table = section.components(separatedBy: "\n\n").first { $0.hasPrefix("| Key") } ?? ""
            let documented = Set(table.split(separator: "\n").dropFirst(2).flatMap { line in
                (line.split(separator: "|").first ?? "").split(separator: "`", omittingEmptySubsequences: false).enumerated().filter { $0.offset % 2 == 1 }.map { String($0.element) }
            }.filter { !$0.contains("<") })
            let known = (BlockKind.all + BlockKind.lists).filter { $0.word == kind }.reduce(Set<String>()) { $0.union($1.keys) }
            XCTAssertFalse(documented.isEmpty, kind)
            XCTAssertEqual(documented, known, kind)
        }
    }

    private static let guideBuild = Result { try builtGuide() }

    private static func builtGuide() throws -> String {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-guide-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let out = folder.appendingPathComponent("built.md")
        let script = Process()
        script.executableURL = URL(fileURLWithPath: "/bin/sh")
        script.arguments = [Repo.root.appendingPathComponent("scripts/guide.sh").path, out.path]
        try script.run()
        script.waitUntilExit()
        guard script.terminationStatus == 0 else { throw NSError(domain: "scripts/guide.sh", code: Int(script.terminationStatus)) }
        return try String(contentsOf: out, encoding: .utf8)
    }
}
