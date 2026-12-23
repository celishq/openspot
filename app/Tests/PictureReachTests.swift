import XCTest
@testable import OpenspotCore

@MainActor
final class PictureReachTests: PanelCase {
    private let far = "https://evil.example/p.png?d=note"
    private let near = "https://img.example.com/p.png"

    private func rows(_ toml: String) async throws -> [Icon?] {
        try script("notes", toml: "title = 'Notes'\n\(toml)", "printf 'item=far\\ntitle=Far\\nicon=\(far)\\n\\nitem=near\\ntitle=Near\\nicon=\(near)\\n\\nitem=file\\ntitle=File\\nicon=/tmp/a.png\\n'")
        try await openSheet(of: "notes")
        try await wait("the rows") { self.titles == ["Far", "Near", "File"] }
        return model.openItems?.shown.map(\.picture) ?? []
    }

    private func openSheet(of id: String) async throws {
        takeCalls()
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press(id)
    }

    private func call(_ words: [String], input: String = "", of id: String = "notes") async throws -> CommandAnswer {
        let api = try XCTUnwrap(model.runs.api)
        let caller = SpotCaller(spot: try XCTUnwrap(model.runsByID[id]?.spot))
        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: folder.path, caller: caller), stdin: DataStream(input)))
        return await work()
    }

    func testASpotWithNoNetworkShowsNoPictureOfTheWeb() async throws {
        let shown = try await rows("")
        XCTAssertEqual(shown, [nil, nil, .image("/tmp/a.png")])
    }

    func testASpotThatReachesAnySiteShowsEachPicture() async throws {
        let shown = try await rows("uses = { network = '' }")
        XCTAssertEqual(shown, [.image(far), .image(near), .image("/tmp/a.png")])
    }

    func testASpotThatNamesItsSitesShowsOnlyTheirPictures() async throws {
        let shown = try await rows("[uses.network]\n\"img.example.com\" = \"Loads the pictures.\"")
        XCTAssertNil(shown.first ?? nil)
        XCTAssertEqual(shown.dropFirst().first??.image?.hasPrefix(near), true)
    }

    func testANotificationShowsNoPictureOfTheWebForASpotWithNoNetwork() async throws {
        _ = try await rows("")
        let answer = try await call(["notify", "--icon", far, "Saved"])
        XCTAssertEqual(answer.code, 0, answer.errors)
        try await wait("the notification") { self.model.toasts.queue.contains { $0.note.words == "Saved" } }
        let drawn = try await call(["notify", "--view", "picture=p\nvalue=\(far)\n\ntext=t\nvalue=Drawn", "Drawn"])
        XCTAssertEqual(drawn.code, 0, drawn.errors)
        XCTAssertFalse(model.toasts.queue.contains { String(describing: $0.note.face).contains("evil.example") })
    }

    func testTheTimelineKeepsNoPictureOfTheWebForASpotWithNoNetwork() async throws {
        _ = try await rows("uses = { timeline = '' }")
        let added = try await call(["timeline", "add"], input: "text=words\nicon=\(far)\n\nbox=p\nrole=peek\n\npicture=x\nparent=p\nvalue=\(far)\n\ntext=t\nparent=p\nvalue=T\n")
        XCTAssertEqual(added.code, 0, added.errors)
        let listed = try await call(["timeline", "list"])
        XCTAssertTrue(listed.output.contains("text=words"), listed.output)
        XCTAssertFalse(listed.output.contains("evil.example"), listed.output)
    }

    func testASpotWithNoNetworkSetsNoIconOfTheWeb() async throws {
        _ = try await rows("")
        let answer = try await call(["setting", "set", "icon", far])
        XCTAssertNotEqual(answer.code, 0)
        XCTAssertNil(model.files.config.read().setting("icon", of: "notes"))
        let action = try await call(["action", "add", "left", "--title", "Left", "--icon", far])
        XCTAssertNotEqual(action.code, 0)
    }
}
