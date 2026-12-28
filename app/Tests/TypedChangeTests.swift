import XCTest
@testable import OpenspotCore

@MainActor
final class TypedChangeTests: PanelCase {
    func testWordsTypedJustBeforeTheSheetClosesStillReachTheSpot() async throws {
        let kept = try temporaryFolder().appendingPathComponent("kept")
        try script("note", toml: "title = 'Note'\n\n[actions.note]\n\n\(TestSpot.sheet)", "case \"$1\" in note) sed -n 's/^input.openspot.value=//p' > '\(kept.path)' ;; *) printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\nvariant=multiline\\nvalue=a\\n' ;; esac")
        await model.reload()
        model.press("note")
        try await wait("the open sheet") { self.model.openParts?.selectedPart?.id == "note" }
        let part = try XCTUnwrap(model.openParts?.selectedPart)

        model.set(part, of: "note", to: "ab", in: .sheet("note"))
        XCTAssertTrue(model.stepBack())

        try await wait("the kept words") { (try? String(contentsOf: kept, encoding: .utf8)) == "ab\n" }
    }
}
