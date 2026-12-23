import XCTest
@testable import OpenspotCore

final class SpotEventTests: XCTestCase {
    private func table() throws -> DocTable {
        try RepoDoc("docs/reference/protocol.md").table("Event", under: "Events")
    }

    private func inputs(of row: [String: String]) -> Set<String> {
        Set((row["Inputs"] ?? "").components(separatedBy: "; ").flatMap { DocTable.codes(in: $0.components(separatedBy: ":")[0]) })
    }

    private func sent(_ event: SpotEvent) -> Set<String> {
        let tags = [["wait", "1"], ["from", "a"], ["subject", "a"]]
        let kinds = [EventName.channelMessage: 1, EventName.channelRemove: GiftMessage.removalKind]
        if let kind = kinds[event.name] {
            let gift = GiftMessage(id: "1", kind: kind, sender: "a", createdAt: 1, tags: tags, content: "a")
            return Set(ChannelMessage(gift, version: "v1", in: "a", named: "a").message.inputs.map(\.key))
        }
        let hasText = [EventName.sheetText, EventName.sheetMore].contains(event.name)
        let unsent: Set<String> = event.takesValue || hasText ? [] : ["openspot.value"]
        return Set(ScriptEntry.event(event.name).inputs.map(\.name)).subtracting(unsent)
    }

    func testTheTableOfEventsHoldsEachEventOnce() throws {
        XCTAssertEqual(try table().keys(of: "Event").sorted(), SpotEvent.all.map(\.name).sorted())
    }

    func testTheRowOfAnEventSaysItsModeItsRegexItsSkipAndItsUse() throws {
        for row in try table().rows {
            let name = try XCTUnwrap(DocTable.codes(in: row["Event"] ?? "").first)
            let event = try XCTUnwrap(SpotEvent.named(name), name)
            XCTAssertEqual(row["Mode"], event.runsAlone || name == EventName.spotInstall ? "act" : "read", name)
            XCTAssertEqual(row["Regex"], event.takesValue ? "yes" : "no", name)
            XCTAssertEqual(row["Skip"], event.runsAlone ? "no" : "yes", name)
            let use = RepoDoc.matches("Needs the use `([^`]+)`", in: row["When it comes"] ?? "").first?[1]
            XCTAssertEqual(use, event.needs?.rawValue, name)
        }
    }

    func testTheRowOfAnEventNamesEachInputThatComesWithIt() throws {
        for row in try table().rows {
            let name = try XCTUnwrap(DocTable.codes(in: row["Event"] ?? "").first)
            if ShowEvent.options.contains(name) { continue }
            let event = try XCTUnwrap(SpotEvent.named(name), name)
            XCTAssertEqual(Set(inputs(of: row).map { "openspot.\($0)" }), sent(event), name)
        }
    }

    func testTheTableOfWordsNamesEachWordAndItsInputs() throws {
        let rows = try RepoDoc("docs/reference/protocol.md").table("Word", under: "When each word comes").rows
        let words = Dictionary(uniqueKeysWithValues: rows.map { (DocTable.codes(in: $0["Word"] ?? "").first ?? "", $0) })

        XCTAssertEqual(
            Set(words.keys.filter { !$0.contains("<") }),
            Set(ScriptEntry.all.map(\.name) + [EventName.attachmentPick, EventName.settingChange])
        )
        for entry in ScriptEntry.all + [.settingChange] where entry != .show {
            let named = inputs(of: words[entry.name] ?? [:]).filter { !$0.contains("<") }
            XCTAssertEqual(Set(named.map { "openspot.\($0)" }), Set(entry.inputs.map(\.name)), entry.name)
        }
    }

    func testAnEventThatTakesNoValueIsMarkedSo() {
        XCTAssertEqual(SpotEvent.named(EventName.calendarChange)?.takesValue, false)
        XCTAssertEqual(SpotEvent.named(EventName.powerChange)?.takesValue, true)
        XCTAssertNil(SpotEvent.named("openspot.sheet.close"))
        XCTAssertNil(SpotEvent.named("power.change"))
    }
}
