import XCTest
@testable import OpenspotCore

@MainActor
final class AttachmentLookTests: AttachmentCase {
    private let safari = MacApp(id: "com.apple.Safari", pid: 1, path: "/Applications/Safari.app")
    private let safariIcon = Icon.file("/Applications/Safari.app")
    private let picture = Icon.image("/spots/tab.spot/tab.png")

    private func look(over front: MacApp?, own: Icon?, value: Thing? = nil) -> Icon? {
        var stack = AttachmentStack(fit: 3)
        stack.open(over: front, sources: [("tab", own, true)], at: Date(timeIntervalSince1970: 0))
        if let value { stack.fill("tab", with: value, icon: own) }
        return stack.chips.first?.icon
    }

    func testTheIconOfTheValueComesBeforeThePictureOfTheSpotAndTheApp() {
        let value = { (icon: String) in Thing(url: "https://a.com", app: "com.apple.Safari", icon: Icon(text: icon)) }

        XCTAssertEqual(look(over: safari, own: picture, value: value("star")), .symbol("star"))
        XCTAssertEqual(look(over: safari, own: picture, value: value("/tmp/a.png")), .image("/tmp/a.png"))
        XCTAssertEqual(look(over: safari, own: picture, value: value("https://a.com/b.png")), .image("https://a.com/b.png"))
        XCTAssertEqual(look(over: safari, own: picture, value: value("/Applications/Notes.app")), .file("/Applications/Notes.app"))
        XCTAssertEqual(look(over: safari, own: picture, value: value("★")), .glyph("★"))
        XCTAssertEqual(look(over: safari, own: picture, value: value("#ff3b30")), .color("#ff3b30"))
    }

    func testThePictureOfTheSpotComesBeforeTheAppAtRestAndWithAValue() {
        XCTAssertEqual(look(over: safari, own: picture), picture)
        XCTAssertEqual(look(over: safari, own: picture, value: Thing(url: "https://a.com", app: "com.apple.Safari")), picture)
    }

    func testTheAppComesBeforeTheSymbolOfTheSpot() {
        XCTAssertEqual(look(over: safari, own: .symbol("globe")), safariIcon)
        XCTAssertEqual(look(over: safari, own: .symbol("globe"), value: Thing(url: "https://a.com", app: "com.apple.Safari")), safariIcon)
    }

    func testTheSymbolOfTheSpotShowsWithNoApp() {
        XCTAssertEqual(look(over: nil, own: .symbol("globe"), value: Thing(text: "hola")), .symbol("globe"))
        XCTAssertEqual(look(over: nil, own: nil, value: Thing(text: "hola")), .symbol(Thing.Kind.text.symbol))
    }

    func testAttachmentAddTakesAnIconInItsWordsAndOnStdin() async throws {
        try taker(takes: "'url', 'text'")
        try pickSource(runs: "\(cli) attachment add url=https://a.com icon=star")
        try pickSource("selection", runs: "printf 'text=hola\\nicon=★\\n' | \(cli) attachment add")
        await openPanel()

        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))

        try await wait("both values") { self.chips.count == 2 && self.chips.allSatisfy { $0.value != nil } }
        XCTAssertEqual(chips.first { $0.spot == "tab" }?.value?.icon, .symbol("star"))
        XCTAssertEqual(chips.first { $0.spot == "tab" }?.icon, .symbol("star"))
        XCTAssertEqual(chips.first { $0.spot == "selection" }?.icon, .glyph("★"))
    }
}
