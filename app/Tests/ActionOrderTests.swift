import XCTest
@testable import OpenspotCore

@MainActor
final class ActionOrderTests: AttachmentCase {
    private func clips(_ more: String = "") throws {
        let actions = [("cut", "Cut"), ("trim", "Trim"), ("play", "Play")].map { "[actions.\($0.0)]\ntitle = '\($0.1)'\noffers = ['attachments']\ninputs.file = { type = 'file', required = true }\n\(more)" }
        try script("clips", toml: "title = 'Clips'\n" + actions.joined(separator: "\n"), "case \"$1\" in show|\"\") printf 'text=x\\ntitle=Clips\\n' ;; esac")
    }

    private func order(_ lines: String) throws {
        let config = folder.appendingPathComponent("config", isDirectory: true)
        try FileManager.default.createDirectory(at: config, withIntermediateDirectories: true)
        try "[action-order]\n\(lines)\n".write(to: config.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)
    }

    private func openMovie() async throws {
        let movie = path("a.mov")
        FileManager.default.createFile(atPath: movie, contents: Data())
        try source("finder", adds: "file='\(movie)'")
        host.frontApp = FrontApp(bundleID: "com.apple.finder")
        await open()
        try await wait("the value of the file") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
    }

    private var shown: [String] {
        actions
    }

    func testTheOrderOfFilesPutsItsActionsFirstAlsoForAMovie() async throws {
        try clips()
        try order("file = [\"clips.play\", \"*\"]")

        try await openMovie()

        XCTAssertEqual(shown, ["Play", "Cut", "Trim"])
    }

    func testTheOrderOfTheExactTypeWinsOverTheOrderOfFiles() async throws {
        try clips()
        try order("file = [\"clips.play\", \"*\"]\nvideo = [\"clips.trim\", \"*\"]")

        try await openMovie()

        XCTAssertEqual(shown, ["Trim", "Cut", "Play"])
    }

    func testAnActionAfterTheStarComesAfterEveryOtherAction() async throws {
        try clips()
        try order("file = [\"*\", \"clips.cut\"]")

        try await openMovie()

        XCTAssertEqual(shown, ["Trim", "Play", "Cut"])
    }

    private func openLink() async throws {
        for name in ["keep", "save"] { try taker(name, takes: "'url'") }
        try source(adds: "url=https://example.com/a title=A")
        await open()
        try await wait("the value of the tab") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
    }

    func testHoldingOptionMarksTheSelectedActionAlwaysFirstAndOptionReturnPutsItFirstForItsType() async throws {
        try await openLink()
        XCTAssertEqual(shown, ["keep", "save"])
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))

        model.hold(.option)

        let menu = try XCTUnwrap(model.menu)
        XCTAssertEqual(menu.shown.map { menu.title(of: $0) }, ["keep", "save · Always first"])
        XCTAssertTrue(model.hint.hasPrefix("⌥⏎ Always first"))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        model.hold([])

        try await wait("the run of save") { self.log("save-drops").count == 2 }
        XCTAssertEqual(model.config.actionOrder.lists[.link], ["save.url", "*"])
        let text = try String(contentsOf: folder.appendingPathComponent("config/config.toml"), encoding: .utf8)
        XCTAssertTrue(text.contains("[action-order]\nlink = [\"save.url\", \"*\"]"), text)

        model.panelWillHide()
        model.panelDidHide()
        model.isShown = false
        await open()
        try await wait("the value of the tab again") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
        XCTAssertEqual(shown, ["save", "keep"])
        XCTAssertEqual(model.menu?.selected, 0)
    }

    func testReleasingOptionGivesBackThePlainTitleAndReturnKeepsTheOrder() async throws {
        try await openLink()
        model.hold(.option)
        model.hold([])

        let menu = try XCTUnwrap(model.menu)
        XCTAssertEqual(menu.shown.map { menu.title(of: $0) }, ["keep", "save"])
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the run of keep") { self.log("keep-drops").count == 2 }
        XCTAssertNil(model.config.actionOrder.lists[.link])
    }

    func testTheContextMenuPageHasATabForEachTypeThatAnActionNamesAndOneForAnOwnOrder() async throws {
        try clips()
        try taker("keep", takes: "'url'")
        await open()

        XCTAssertEqual(model.contextMenuTypes(), [.link, .file])
        XCTAssertEqual(model.contextMenuActions(of: .file).map(\.title), ["Cut", "Trim", "Play"])
        XCTAssertEqual(model.contextMenuActions(of: .file).map(\.spot), ["Clips", "Clips", "Clips"])
        XCTAssertEqual(model.sharedOrder(of: .image), .file)

        model.orderActions(["clips.play", "clips.cut", "clips.trim"], of: .image)

        XCTAssertEqual(model.contextMenuTypes(), [.image, .link, .file])
        XCTAssertNil(model.sharedOrder(of: .image))
        XCTAssertEqual(model.contextMenuActions(of: .image).map(\.title), ["Play", "Cut", "Trim"])
        XCTAssertEqual(model.contextMenuActions(of: .file).map(\.title), ["Cut", "Trim", "Play"])
        XCTAssertEqual(model.config.actionOrder.lists[.image], ["clips.play", "clips.cut", "clips.trim", "*"])

        model.resetActionOrder(of: .image)

        XCTAssertNil(model.config.actionOrder.lists[.image])
        XCTAssertEqual(model.contextMenuTypes(), [.link, .file])
        let text = try String(contentsOf: folder.appendingPathComponent("config/config.toml"), encoding: .utf8)
        XCTAssertFalse(text.contains("image ="), text)
    }

    func testADragOfAnActionInTheMenuWritesTheOrderOfItsType() async throws {
        try clips()
        try await openMovie()
        XCTAssertEqual(shown, ["Cut", "Trim", "Play"])

        model.moveMenuRow(2, to: 0)

        XCTAssertEqual(shown, ["Play", "Cut", "Trim"])
        XCTAssertEqual(model.menu?.selected, 0)
        XCTAssertEqual(model.config.actionOrder.lists[.video], ["clips.play", "clips.cut", "clips.trim", "*"])
    }

    func testADragWhileASearchHidesAnActionKeepsItsPlaceAndTheSearch() async throws {
        try clips()
        try order("file = [\"clips.play\", \"clips.trim\", \"clips.cut\", \"*\"]")
        try await openMovie()
        model.searchMenu("t")
        XCTAssertEqual(Set(shown), ["Cut", "Trim"])
        let cut = try XCTUnwrap(shown.firstIndex(of: "Cut")), trim = try XCTUnwrap(shown.firstIndex(of: "Trim"))

        model.moveMenuRow(cut, to: trim)

        XCTAssertEqual(model.config.actionOrder.lists[.video], cut < trim ? ["clips.play", "clips.trim", "clips.cut", "*"] : ["clips.play", "clips.cut", "clips.trim", "*"])
        XCTAssertEqual(model.menu?.query, "t")
    }

    func testAClickWhileOptionIsHeldPutsTheActionFirst() async throws {
        try await openLink()
        model.hold(.option)

        model.pressMenu(row: 1)

        try await wait("the run of save") { self.log("save-drops").count == 2 }
        XCTAssertEqual(model.config.actionOrder.lists[.link], ["save.url", "*"])
    }

    func testEscClosesTheMenuOfAChipOnceAndLeavesTheChips() async throws {
        try await openLink()
        host.heldEnds = []
        let motions = host.motions.count

        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))

        XCTAssertEqual(host.motions.dropFirst(motions).filter { $0 == .grow(isOpen: false) }.count, 2, "\(host.motions.dropFirst(motions))")
        XCTAssertFalse(model.attachments.isOn)
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.menuSession)
    }

    func testTheSelectedCardTakesNoFocusUnderTheMenuOfAChipAndEveryCardDims() async throws {
        try await openLink()

        try await wait("the grown menu") { self.model.menuSession?.isGrown == true }

        XCTAssertEqual(model.focus(ofCard: model.selected), .none)
        XCTAssertTrue(model.isChipMenu && model.gridShade.isOn)
        XCTAssertTrue(model.placements.allSatisfy { model.gridShade.dims($0.index) })
        XCTAssertFalse(model.gridShade.coversField)
    }

    func testTheHeadOfTheMenuKeepsOneHeightAndFitsItsPartsInIt() throws {
        let chip = try XCTUnwrap(AttachmentDetails(headState: AttachmentChip(source: "tab", app: nil, look: .symbol("link"), state: .loading)))
        let heads = [Subject(url: "https://example.com/a", title: "A"), Subject(text: String(repeating: "word ", count: 80)), Subject(files: FileKinds(["/a/Invoice.pdf"]))].map(AttachmentDetails.init(head:)) + [chip]

        XCTAssertEqual(Set(heads.map(\.room)), [SpotTokens.menuHeadRoom])
        XCTAssertEqual(2 * SpotTokens.menuPadding + SpotTokens.menuHeadContent(room: SpotTokens.menuHeadRoom) + SpotTokens.dividerHeight, SpotTokens.menuHeadRoom, accuracy: 0.001)
    }

    func testALinkOrATextTakesTwoLinesForItsTitleAndAFileOne() {
        let classes = { (value: Subject) in AttachmentDetails(head: value).blocks.first { $0.firstLine == "text=words" }?.value("class") ?? "" }

        XCTAssertTrue(classes(Subject(url: "https://example.com/a", title: "A")).contains("line-clamp-2"))
        XCTAssertTrue(classes(Subject(text: "Dear Ann")).contains("line-clamp-2"))
        XCTAssertTrue(classes(Subject(files: FileKinds(["/a/Invoice.pdf"]))).contains("truncate"))
    }

    func testTheHeadPutsItsWordsFirstAndItsIconOrPictureAfterThem() throws {
        let failed = try XCTUnwrap(AttachmentDetails(headState: AttachmentChip(source: "tab", app: nil, look: .symbol("link"), state: .failed(Failure("Openspot can't read Safari.")))))
        let file = AttachmentDetails(head: Subject(files: FileKinds(["/a/Invoice.pdf"])))

        XCTAssertEqual(failed.blocks.map(\.firstLine).dropFirst(), ["box=lines", "text=words", "icon=symbol"])
        XCTAssertEqual(file.blocks.map(\.firstLine).dropFirst(), ["box=lines", "text=words", "text=caption", "picture=picture"])
    }

    func testTheHeadSaysWhatTheThingIsInANameAndALineOfFacts() {
        let long = "Invoice for the services of November 2026 final version two.pdf"
        let file = AttachmentDetails.facts(of: Subject(files: FileKinds(["/Users/a/Downloads/\(long)"])))
        let link = AttachmentDetails.facts(of: Subject(url: "https://github.com/o/r/pull/12", title: "Fix the menu"))
        let text = AttachmentDetails.facts(of: Subject(text: "Dear Ann,\nthank you"))
        let colour = AttachmentDetails.facts(of: Subject(text: "#ff8800"))

        XCTAssertEqual(file.caption, "Downloads · PDF")
        XCTAssertTrue(file.title.hasSuffix("two.pdf") && file.title.contains("…"), file.title)
        XCTAssertEqual(file.title.count, SpotTokens.menuHeadCharacters)
        XCTAssertEqual(file.picture, "/Users/a/Downloads/\(long)")
        XCTAssertEqual([link.title, link.caption], ["Fix the menu", "github.com"])
        XCTAssertNil(link.picture)
        XCTAssertEqual([text.title, text.caption], ["Dear Ann,", "4 words"])
        XCTAssertEqual([colour.title, colour.caption, colour.picture], ["#ff8800", "Colour", "#ff8800"])
    }

    func testTheMenuOfAChipIsFourColumnsWideWithItsRightEdgeUnderTheChip() async throws {
        try script("long", toml: "title = 'Long'\n[actions.url]\ntitle = 'Translate into every language of the world'\noffers = ['attachments']\ninputs.url = { type = 'url', required = true }", "true")
        try await openLink()
        let menu = try XCTUnwrap(model.menu)
        let bounds = ActionMenuFrame.bounds(under: SpotTokens.gridTop)

        let frame = ActionMenuFrame(item: SpotsModel.chipAnchor, menu: menu, bounds: bounds)

        XCTAssertEqual(frame.rect.width, SpotTokens.menuMaxWidth)
        XCTAssertEqual(frame.rect.maxX, min(SpotsModel.chipAnchor.maxX, bounds.maxX), accuracy: 0.5)
    }

    func testUpFromTheFirstActionSelectsTheTopRowAndReturnGrowsItToTheWholeText() async throws {
        let words = String(repeating: "word ", count: 120)
        try taker("reader", takes: "'text'")
        try source(adds: "'text=\(words)'")
        await open()
        try await wait("the value of the text") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
        let room = try XCTUnwrap(model.menu?.headRoom)

        XCTAssertTrue(model.handleKey(ActionKey(name: "up")))
        XCTAssertEqual(model.menu?.isHeadSelected, true)
        XCTAssertNil(model.menu?.selectedRow)
        XCTAssertTrue(model.hint.hasPrefix("⏎ Show More"))
        let motions = host.motions.count
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        XCTAssertEqual(model.menu?.isHeadOpen, true)
        XCTAssertGreaterThan(try XCTUnwrap(model.menu?.headRoom), room)
        XCTAssertEqual(model.menu?.shownHead?.label, String(words.prefix(Peek.textLimit)))
        XCTAssertEqual(Array(host.motions.dropFirst(motions)), [.grow(isOpen: true)])
        XCTAssertEqual(log("reader-drops"), [])
        XCTAssertTrue(model.hint.hasPrefix("⏎ Show Less"))
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.menu?.selectedRow?.title, "reader")
        model.pressMenuHead()
        XCTAssertEqual(model.menu?.isHeadOpen, false)
        XCTAssertEqual(model.menu?.headRoom, room)
    }

    func testUpDoesNotStopOnATopRowThatHoldsNoMore() async throws {
        try await openLink()

        XCTAssertTrue(model.handleKey(ActionKey(name: "up")))
        model.pressMenuHead()

        XCTAssertEqual(model.menu?.isHeadSelected, false)
        XCTAssertEqual(model.menu?.selectedRow?.title, "keep")
        XCTAssertEqual(log("keep-drops"), [])
    }

    func testTheFirstEscClearsTheSearchOfTheMenuAndTheNextClosesIt() async throws {
        try await openLink()
        model.searchMenu("sa")
        XCTAssertEqual(shown, ["save"])

        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))

        XCTAssertEqual(model.menu?.query, "")
        XCTAssertEqual(shown, ["keep", "save"])
        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))
        XCTAssertNil(model.menu)
        XCTAssertFalse(model.attachments.isOn)
    }

    func testAnOrderOfAnUnknownTypeIsAFaultOfTheConfig() {
        let config = Config(text: "[action-order]\nmovie = [\"clips.cut\"]\n")

        XCTAssertEqual(config.faults, ["config.toml: action-order has movie, which is not a type. Use image, video, audio, text, link, color, file, folder, spot."])
    }

    func testAnActionThatTakesNoCopiesSkipsAThingThatOpenspotKeepsACopyOf() async throws {
        try clips("copies = false")
        await open()
        let spot = try XCTUnwrap(model.sheets["clips"]?.spot)
        let file = Subject(files: FileKinds(["/a/shot.png"]))
        let copied = Subject(.files(FileKinds(["/a/shot.png"])), title: "Copied image", rest: .clipboard(ClipboardCopy(count: 1, image: URL(fileURLWithPath: "/a/shot.png"))))

        XCTAssertTrue(spot.offers(file))
        XCTAssertFalse(spot.offers(copied))
    }
}
