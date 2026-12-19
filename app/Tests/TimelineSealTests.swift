import XCTest
@testable import OpenspotCore

final class TimelineSealTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private var store: URL {
        folder.appendingPathComponent("timeline", isDirectory: true)
    }

    private func disk() throws -> String {
        let files = FileManager.default.enumerator(at: store, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL }.filter { $0.pathExtension == "jsonl" || $0.lastPathComponent == "peek.frame" } ?? []
        return try files.map { try String(decoding: Data(contentsOf: $0), as: UTF8.self) }.joined(separator: "\n")
    }

    func testAnEntryAndItsPeekReadBackButTheDiskHoldsNoneOfTheirText() throws {
        let now = Date()
        let peek = TextBlock.blocks(in: "peek=p\nrole=peek\n\ntext=t\nparent=p\nvalue=Lisbon peek\n")
        _ = try Timeline(folder: store).add(Timeline.Draft(kind: .text, values: ["Rua Augusta 24"], app: "com.apple.Mail", peek: peek), of: "notes", at: now)

        let entries = Timeline(folder: store).list(Timeline.Query(), at: now) ?? []

        XCTAssertEqual(entries.map(\.value), ["Rua Augusta 24"])
        XCTAssertTrue(Timeline(folder: store).peek(of: try XCTUnwrap(entries.first))?.contains("Lisbon peek") == true)
        let text = try disk()
        XCTAssertFalse(text.isEmpty)
        XCTAssertFalse(text.contains("Rua Augusta"))
        XCTAssertFalse(text.contains("com.apple.Mail"))
        XCTAssertFalse(text.contains("Lisbon"))
    }

    func testAPlainDayOfAnOlderVersionIsSealedAtTheFirstRead() throws {
        let entry = TimelineEntry(id: "a1", spot: "notes", at: Date(), kind: .text, value: "plain copy", textFile: nil, files: [], title: "plain copy", app: nil, icon: nil, detail: nil, key: nil, session: nil, bytes: 10, peekFile: nil, forgotten: nil, tags: nil)
        let day = store.appendingPathComponent("notes/\(Self.day(entry.at)).jsonl")
        try FileManager.default.createDirectory(at: day.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (JSONEncoder().encode(entry) + Data("\n".utf8)).write(to: day)

        let entries = Timeline(folder: store).list(Timeline.Query(), at: Date()) ?? []

        XCTAssertEqual(entries.map(\.value), ["plain copy"])
        XCTAssertFalse(try disk().contains("plain copy"))
    }

    func testAnotherKeyReadsNothing() throws {
        let now = Date()
        _ = try Timeline(folder: store).add(Timeline.Draft(kind: .text, values: ["mine"]), of: "notes", at: now)

        let other = Timeline(folder: store, key: TimelineKey(file: folder.appendingPathComponent("other.key")))

        XCTAssertEqual(other.list(Timeline.Query(), at: now)?.map(\.value) ?? [], [])
    }

    func testASealedSessionReadsBack() throws {
        var draft = Timeline.Draft(kind: .text, values: ["parts"], title: "parts")
        var flow = Flow()
        flow.push(FlowSheet(spot: "parts"))
        draft.session = SessionPlace(flow: flow, query: "")
        _ = try Timeline(folder: store).add(draft, of: "openspot", at: Date())

        XCTAssertEqual(Timeline(folder: store).sessions(of: "openspot", before: nil, limit: 5).map(\.value), ["parts"])
    }

    private static func day(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "GMT") ?? .current
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
