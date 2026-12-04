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
        model.menu?.shown.filter { $0.action != .settings }.map(\.title) ?? []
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
        XCTAssertEqual(menu.shown.map { menu.title(of: $0) }, ["keep", "save · Always first", "Settings"])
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
        XCTAssertEqual(menu.shown.map { menu.title(of: $0) }, ["keep", "save", "Settings"])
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

    func testTheMenuOfAnOrderShowsItsActionsAsThePanelDoesWithReturnOnTheFirstAndEveryRowMoving() async throws {
        try clips()
        await open()
        let order = try XCTUnwrap(model.contextMenuOrders.first { $0.type == .file })

        let menu = ActionMenu.preview(of: order)

        XCTAssertEqual(menu.shown.map(\.title), ["Cut", "Trim", "Play"])
        XCTAssertEqual(menu.shown.map(\.keyLabel), ["⏎", "", ""])
        XCTAssertEqual(menu.movable, 0..<3)
        XCTAssertFalse(menu.isSearchable)
    }

    func testAnOrderMovedPutsTheActionInTheSlotItWasDroppedOn() async throws {
        try clips()
        await open()
        let order = try XCTUnwrap(model.contextMenuOrders.first { $0.type == .file })

        XCTAssertEqual(order.moved(from: 2, to: 0), ["clips.play", "clips.cut", "clips.trim", "*"])
        XCTAssertEqual(order.moved(from: 0, to: 2), ["clips.trim", "clips.play", "clips.cut", "*"])
        XCTAssertNil(order.moved(from: 0, to: 3))
    }

    func testOnlyTheActionsOfAThingMoveInItsMenu() async throws {
        try clips()
        try await openMovie()

        XCTAssertEqual(model.menu?.movable, 0..<3)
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
        XCTAssertTrue(model.isChipMenu && model.panelShade.isOn)
        XCTAssertTrue(model.placements.allSatisfy { model.panelShade.dims($0.index) })
        XCTAssertFalse(model.panelShade.coversField)
    }

    func testTheHeadOfTheMenuKeepsOneHeightAndFitsItsPartsInIt() throws {
        let chip = try XCTUnwrap(ThingHead(AttachmentChip(source: "tab", app: nil, look: .symbol("link"), state: .loading)))
        let heads = [Thing(url: "https://example.com/a", title: "A"), Thing(text: String(repeating: "word ", count: 80)), Thing(files: FileKinds(["/a/Invoice.pdf"]))].map { ThingHead($0) } + [chip]

        XCTAssertEqual(Set(heads.map(\.room)), [SpotTokens.menuHeadRoom])
        XCTAssertEqual(2 * SpotTokens.menuPadding + SpotTokens.menuHeadContent(room: SpotTokens.menuHeadRoom) + SpotTokens.dividerHeight, SpotTokens.menuHeadRoom, accuracy: 0.001)
    }

    func testALinkOrATextTakesTwoLinesForItsTitleAndAFileOne() {
        let classes = { (value: Thing) in ThingHead(value).blocks.first { $0.firstLine == "text=words" }?.value("class") ?? "" }

        XCTAssertTrue(classes(Thing(url: "https://example.com/a", title: "A")).contains("line-clamp-2"))
        XCTAssertTrue(classes(Thing(text: "Dear Ann")).contains("line-clamp-2"))
        XCTAssertTrue(classes(Thing(files: FileKinds(["/a/Invoice.pdf"]))).contains("truncate"))
    }

    func testTheHeadPutsItsWordsFirstAndItsIconOrPictureAfterThem() throws {
        let failed = try XCTUnwrap(ThingHead(AttachmentChip(source: "tab", app: nil, look: .symbol("link"), state: .failed(Failure("Openspot can't read Safari.")))))
        let file = ThingHead(Thing(files: FileKinds(["/a/Invoice.pdf"])))

        XCTAssertEqual(failed.blocks.map(\.firstLine).dropFirst(), ["box=lines", "text=words", "icon=symbol"])
        XCTAssertEqual(file.blocks.map(\.firstLine).dropFirst(), ["box=lines", "text=words", "text=caption", "picture=picture"])
    }

    func testAFileReadFromDiskShowsItsSizeAndItsDayInTheFacts() throws {
        let folder = try temporaryFolder()
        let file = folder.appendingPathComponent("Invoice.pdf")
        try Data(count: 2_400_000).write(to: file)
        let day = Date(timeIntervalSinceNow: -86_400)
        try FileManager.default.setAttributes([.modificationDate: day], ofItemAtPath: file.path)

        let facts = ThingFacts(Thing(files: FileKinds.Disk().read([file.path])))

        XCTAssertEqual(facts.caption, "\(folder.lastPathComponent) · \(Int64(2_400_000).formatted(.byteCount(style: .file))) · Yesterday")
        XCTAssertNil(ThingFacts.day(day.addingTimeInterval(86_400)))
    }

    func testTheHeadSaysWhatTheThingIsInANameAndALineOfFacts() {
        let long = "Invoice for the services of November 2026 final version two.pdf"
        let file = ThingFacts(Thing(files: FileKinds(["/Users/a/Downloads/\(long)"])))
        let link = ThingFacts(Thing(url: "https://github.com/o/r/pull/12", title: "Fix the menu"))
        let text = ThingFacts(Thing(text: "Dear Ann,\nthank you"))
        let colour = ThingFacts(Thing(text: "#ff8800"))

        let picture = ThingFacts(Thing(files: FileKinds(["/Users/a/Desktop/\(long.replacingOccurrences(of: ".pdf", with: ".png"))"])))
        let bare = ThingFacts(Thing(files: FileKinds(["/Users/a/Downloads/Makefile"])))

        XCTAssertEqual(file.caption, "Downloads")
        XCTAssertEqual(bare.caption, "Downloads · File")
        XCTAssertTrue(file.title.hasSuffix("two.pdf") && file.title.contains("…"), file.title)
        XCTAssertEqual(file.title.count, SpotTokens.menuHeadCharacters)
        XCTAssertEqual(picture.title.count, SpotTokens.menuHeadWideCharacters)
        XCTAssertGreaterThan(SpotTokens.menuHeadWideCharacters, SpotTokens.menuHeadCharacters)
        XCTAssertEqual(file.picture, "/Users/a/Downloads/\(long)")
        XCTAssertEqual([link.title, link.caption], ["Fix the menu", "github.com"])
        XCTAssertNil(link.picture)
        XCTAssertEqual([text.title, text.caption], ["Dear Ann,", "4 words"])
        XCTAssertEqual([colour.title, colour.caption, colour.picture], ["#ff8800", "Colour", "#ff8800"])
    }

    func testTheMenuOfAChipIsThreeColumnsWideWithItsRightEdgeUnderTheChip() async throws {
        try script("long", toml: "title = 'Long'\n[actions.url]\ntitle = 'Translate into every language of the world'\noffers = ['attachments']\ninputs.url = { type = 'url', required = true }", "true")
        try await openLink()
        let menu = try XCTUnwrap(model.menu)
        let bounds = ActionMenuFrame.bounds(under: SpotTokens.panelTop)

        let frame = ActionMenuFrame(item: AttachmentLayout.anchor, menu: menu, bounds: bounds)

        XCTAssertEqual(frame.rect.width, SpotTokens.menuWidth)
        XCTAssertEqual(frame.rect.maxX, min(AttachmentLayout.anchor.maxX, bounds.maxX), accuracy: 0.5)
    }

    func testASearchThatMatchesNoActionSaysSoInARowOfItsOwn() async throws {
        try await openLink()
        let lines = try XCTUnwrap(model.menu?.lines)

        model.searchMenu("zzz")

        XCTAssertEqual(shown, [])
        XCTAssertEqual(model.menu?.miss, "No action matches “zzz”")
        XCTAssertEqual(model.menu?.lines, lines - 2)
        model.searchMenu("")
        XCTAssertNil(model.menu?.miss)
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

    func testAPathInputSkipsAThingThatOpenspotKeepsACopyOf() async throws {
        try script("clips", toml: "title = 'Clips'\n[actions.cut]\ntitle = 'Cut'\noffers = ['attachments']\ninputs.file = { type = 'path', required = true }", "true")
        await open()
        let spot = try XCTUnwrap(model.sheets["clips"]?.spot)
        let file = Thing(files: FileKinds(["/a/shot.png"]))
        let copied = Thing(.files(FileKinds(["/a/shot.png"])), title: "Copied image", rest: .clipboard(ClipboardCopy(count: 1, image: URL(fileURLWithPath: "/a/shot.png"))))

        XCTAssertTrue(spot.offers(file))
        XCTAssertFalse(spot.offers(copied))
    }
}
