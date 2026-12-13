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
        XCTAssertTrue(screen.output.contains("(S11)"))
    }

    func testTheHelpOfANounWithNoGuideFilePrintsItsVerbs() async throws {
        let bare = CommandAPI(mac: Mac(guide: nil), places: .test(["OPENSPOT_CONFIG": try temporaryFolder().path]))

        let screen = try await XCTUnwrap(bare.work(for: .test(["help", "screen"])))()

        XCTAssertTrue(screen.output.hasPrefix("openspot screen sources"), screen.output)
        XCTAssertFalse(screen.output.contains("\n#"), screen.output)
    }

    func testTheHelpOfANounPrintsItsVerbsThenItsPage() async throws {
        let reminders = try await answer(["help", "reminders"])
        let calendar = try await answer(["guide", "calendar-and-reminders"])
        let clipboard = try await answer(["help", "clipboard"])

        XCTAssertTrue(reminders.output.hasPrefix("openspot reminders due"), reminders.output)
        XCTAssertTrue(reminders.output.hasSuffix("\n" + calendar.output))
        XCTAssertTrue(calendar.output.contains("(E9)"))
        XCTAssertTrue(clipboard.output.hasPrefix("openspot clipboard copy"))
        XCTAssertFalse(clipboard.output.contains("\n#"))
    }

    func testTheGuidePrintsAFoldAsItsSummaryAndItsTextWithNoTag() {
        let guide = Guide(text: "# Page\n\n<details>\n<summary><code>openspot spot allow &lt;id&gt;</code></summary>\n\n### spot allow\n\nLets a spot use more.\n\n</details>\n")

        XCTAssertEqual(guide.text, "# Page\n\n`openspot spot allow <id>`\n\n### spot allow\n\nLets a spot use more.\n\n")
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
