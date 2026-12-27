import XCTest
@testable import OpenspotCore

@MainActor
final class AttachmentStateTests: AttachmentCase {
    private let tab = ActionKey(name: "tab")
    private let backTab = ActionKey(name: "tab", isShift: true)

    private func openWithTab(takers: [String] = ["keep"]) async throws {
        for name in takers { try taker(name, takes: "'url'") }
        try taker("reader", takes: "'text'")
        try source(adds: "url=https://example.com/a title=A")
        await openPanel()
        try await wait("the value of the tab") { self.model.attachments.stack.chips.first?.value != nil }
    }

    private var shown: [String] {
        model.menu?.shown.filter { $0.action != .settings }.map(\.title) ?? []
    }

    func testTabSelectsTheFirstChipAndShowsItsPreviewAndTheSpotsThatTakeIt() async throws {
        try await openWithTab()

        XCTAssertTrue(model.handleKey(tab))

        XCTAssertEqual(model.attachments.stack.selectedChip?.spot, "tab")
        XCTAssertEqual(model.menu?.head?.label, "A")
        XCTAssertEqual(shown, ["keep"])
        XCTAssertEqual(model.menu?.selected, 0)
    }

    func testASpotOutOfTheContextMenuAddsNoActionToAChipUntilItIsBack() async throws {
        let config = ConfigFile(url: folder.appendingPathComponent("config/config.toml"))
        try FileManager.default.createDirectory(at: config.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try config.change { $0.arrangement.set(.menu, isOn: false, of: "save") }
        try await openWithTab(takers: ["keep", "save"])

        XCTAssertTrue(model.handleKey(tab))
        XCTAssertEqual(shown, ["keep"])
        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))
        model.panelWillHide()
        model.panelDidHide()

        try config.change { $0.arrangement.set(.menu, isOn: true, of: "save") }
        await openPanel()
        try await wait("the value of the tab") { self.model.attachments.stack.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(tab))

        XCTAssertEqual(Set(shown), ["keep", "save"])
    }

    func testTheFooterOffersTabOnceAnAttachmentIsReady() async throws {
        try await openWithTab()

        XCTAssertTrue(model.hint.text.hasPrefix("⇥ Attach"))
        XCTAssertTrue(model.handleKey(tab))
        XCTAssertTrue(model.hint.text.contains("⇥ Next"))
        XCTAssertFalse(model.hint.text.contains("⇥ Attach"))
    }

    func testTypingHidesTheAttachmentsUntilOneIsChosenInNoChangeOfItsOwn() async throws {
        try await openWithTab()
        XCTAssertFalse(model.attachments.isHidden)

        model.search("k")
        XCTAssertTrue(model.attachments.isHidden)
        model.search("")
        XCTAssertFalse(model.attachments.isHidden)
        let writes = host.hiddenWrites.count

        model.search("k")
        XCTAssertTrue(model.attachments.isHidden)
        XCTAssertTrue(model.handleKey(tab))
        XCTAssertFalse(model.attachments.isHidden)
        XCTAssertEqual(host.hiddenWrites.count, writes)

        model.search("k")
        XCTAssertFalse(model.attachments.isHidden)
    }

    func testAReopenWithKeptTextKeepsTheChipsHiddenWhileTheirReadsArrive() async throws {
        try await openWithTab()
        model.search("k")
        XCTAssertTrue(model.attachments.isHidden)
        model.panelWillHide()
        model.panelDidHide()
        let writes = host.hiddenWrites.count

        await openPanel()
        XCTAssertTrue(model.attachments.isHidden)
        try await wait("the value of the tab again") { self.model.attachments.stack.chips.first?.value != nil }

        XCTAssertTrue(model.attachments.isHidden)
        XCTAssertEqual(host.hiddenWrites.count, writes)
    }

    func testAWriteOfTheQueryOrATypedLetterThatHidesTheStackIsOnePlainUpdate() async throws {
        try await openWithTab()
        let written = host.motions.count
        model.query = "k"
        XCTAssertEqual(host.motions.count, written)
        model.query = ""
        let changes = host.motions.count
        let joined = host.joinedHints.count

        model.search("k")

        XCTAssertTrue(model.attachments.isHidden)
        XCTAssertEqual(model.query, "k")
        XCTAssertEqual(host.motions.count, changes)
        XCTAssertEqual(host.joinedHints.count, joined)
    }

    func testAWriteOfTheQueryThatLeavesTheChipsMakesNoChangeOfItsOwn() async throws {
        try await openWithTab()
        XCTAssertTrue(model.handleKey(tab))
        let changes = host.motions.count

        model.query = "/"

        XCTAssertEqual(host.motions.count, changes)
    }

    func testAWriteOfTheEntriesThatDropsTheSourceMakesNoChangeOfItsOwn() async throws {
        try await openWithTab()
        XCTAssertTrue(model.handleKey(tab))
        let changes = host.motions.count

        model.entries = model.entries.filter { $0.id != "tab" }

        XCTAssertEqual(host.motions.count, changes)
    }

    func testTabWritesThePlacedStackAndTheMenuInOneChange() async throws {
        try await openWithTab()
        host.heldEnds = []
        host.motionLength = { $0.length }
        let changes = host.motions.count

        XCTAssertTrue(model.handleKey(tab))

        XCTAssertEqual(host.motions.dropFirst(changes).first, .grow(isOpen: true))
        XCTAssertTrue(model.attachments.stack.motion.isMoving(at: model.runs.clock.now()))
        XCTAssertEqual(model.menu?.head?.label, "A")
    }

    func testATapOnTheAttachmentsWorksTheHintOutOnceByTheEndOfThePress() async throws {
        try await openWithTab()
        model.followHint()
        await Task { @MainActor in }.value
        let takes = model.hintTakes
        let writes = host.hintWrites.count

        model.pressAttachment()

        XCTAssertEqual(model.attachments.stack.selectedChip?.spot, "tab")
        XCTAssertEqual(model.hintTakes - takes, 1)
        XCTAssertEqual(model.panelHint, model.hint)
        XCTAssertEqual(host.hintWrites.count, writes)
    }

    func testTabAndShiftTabTurnTheChipsAndWrap() async throws {
        try taker("reader", takes: "'text', 'url'")
        try source(adds: "url=https://example.com/a")
        try source("selection", adds: "text=hola app=com.apple.Safari")
        await openPanel()
        try await wait("two values") { self.model.attachments.stack.chips.allSatisfy { $0.value != nil } && self.model.attachments.stack.chips.count == 2 }
        let order = model.attachments.stack.layout.places.map(\.chip.source)

        XCTAssertTrue(model.handleKey(tab))
        XCTAssertEqual(model.attachments.stack.selected, order[0])
        XCTAssertEqual(model.attachments.stack.layout.places.map(\.chip.source), order)
        XCTAssertLessThan(model.attachments.stack.layout.places[0].x, model.attachments.stack.layout.places[1].x)
        XCTAssertTrue(model.handleKey(tab))
        XCTAssertEqual(model.attachments.stack.selected, order[1])
        XCTAssertEqual(model.attachments.stack.layout.places.map(\.chip.source), order)
        XCTAssertTrue(model.handleKey(tab))
        XCTAssertEqual(model.attachments.stack.selected, order[0])
        XCTAssertTrue(model.handleKey(backTab))
        XCTAssertEqual(model.attachments.stack.selected, order[1])
    }

    func testEscLeavesTheAttachmentAndBringsBackThePanel() async throws {
        try await openWithTab()
        let panel = shown

        XCTAssertTrue(model.handleKey(tab))
        XCTAssertTrue(model.handleKey(escape))

        XCTAssertFalse(model.attachments.stack.isOn)
        XCTAssertEqual(shown, panel)
        XCTAssertEqual(host.dismissals, 0)
    }

    func testTypingFiltersTheRowsOnceAndKeepsTheActionsAndTheDetails() async throws {
        try script("echo", toml: "title = 'Echo'\n\n[on]\nsearch = true", "printf 'item=x\\ntitle=Echo\\n'")
        try await openWithTab(takers: ["keep", "save"])
        XCTAssertTrue(model.handleKey(tab))
        let builds = model.searchPane.builds
        let fits = model.searchPane.commands.fits

        for text in ["s", "sa", "sav"] {
            model.searchMenu(text)
        }

        XCTAssertEqual(model.searchPane.builds, builds)
        XCTAssertEqual(model.searchPane.commands.fits, fits)
        XCTAssertEqual(model.menu?.head?.label, "A")
        XCTAssertEqual(shown, ["save"])
        XCTAssertEqual(model.menu?.selected, 0)
    }

    func testReturnHandsTheValueToTheActionOfTheSelectedRow() async throws {
        try await openWithTab()
        XCTAssertTrue(model.handleKey(tab))

        pressReturn()

        try await wait("the drop") { self.log("keep-drops").count == 2 }
        XCTAssertEqual(log("keep-drops"), ["input.url=https://example.com/a", "input.openspot.title=A"])
        XCTAssertFalse(model.attachments.stack.isOn)
    }

    func testTabWithNoChipLeavesTheKeyAlone() async throws {
        try taker(takes: "'url'")
        await openPanel()

        XCTAssertFalse(model.handleKey(tab))
        XCTAssertFalse(model.attachments.stack.isOn)
    }

    func testTabAfterASlashCompletesTheWordOfTheSelectedCommand() async throws {
        try script("translate", toml: "title = 'Translate'\n\n[on]\ncommand = ['translate']", "printf 'text=x\\nvalue=Translate\\n'")
        try await openWithTab()
        model.query = "/tra"

        XCTAssertTrue(model.handleKey(tab))

        XCTAssertEqual(model.query, "/translate ")
        XCTAssertFalse(model.attachments.stack.isOn)
    }

    func testASlashRunsItsCommandWhileAChipIsSelected() async throws {
        try script("translate", toml: "title = 'Translate'\n[actions.take]\ntitle = 'Take'\ninputs.url = { type = 'url', required = true }\n\n[on]\ncommand = ['translate']", """
        case "$1" in
          command) echo command >> '\(path("translate-log"))' ;;
          take) echo take >> '\(path("translate-log"))' ;;
          *) printf 'text=x\\nvalue=Translate\\n' ;;
        esac
        """)
        try await openWithTab()
        XCTAssertTrue(model.handleKey(tab))

        model.query = "/translate hola"
        model.runSelected()

        try await wait("the command") { self.log("translate-log") == ["command"] }
    }

    func testASlashThatNamesNoCommandSearchesAndHandsNothingToAnAnswer() async throws {
        try script("echo", toml: "title = 'Echo'\n[actions.take]\ntitle = 'Take'\ninputs.url = { type = 'url', required = true }\n\n[on]\nsearch = true", """
        case "$1" in
          take) echo take >> '\(path("echo-log"))' ;;
          *) printf 'item=x\\ntitle=Echo\\n' ;;
        esac
        """)
        try await openWithTab()
        XCTAssertTrue(model.handleKey(tab))

        model.query = "/zz"
        try await wait("the answer") { self.model.visible.contains { $0.role == .answer } }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.role == .answer }))
        model.runSelected()

        XCTAssertTrue(model.attachments.stack.isOn)
        XCTAssertEqual(log("echo-log"), [])
    }

    func testPointingAtThePreviewLeavesTheSelectionOnItsRow() async throws {
        try await openWithTab()
        XCTAssertTrue(model.handleKey(tab))
        let row = try XCTUnwrap(model.placements.first)

        model.point(at: .panel(CGPoint(x: row.rect.midX, y: row.rect.midY - row.rect.height - SpotTokens.rowGap)))

        XCTAssertEqual(model.selection.card, 0)
        XCTAssertNil(model.pointedCard)
    }

    func testAReopenShowsThePanelAndNoRowsOfTheLastAttachment() async throws {
        try await openWithTab()
        let panel = shown
        XCTAssertTrue(model.handleKey(tab))

        model.panelWillHide()
        model.panelDidHide()
        model.panelWillShow()

        XCTAssertFalse(model.attachments.stack.isOn)
        XCTAssertEqual(shown, panel)
    }

    func testAnotherSourceThatAnswersKeepsTheSelectedRow() async throws {
        try taker("keep", takes: "'url'")
        try taker("save", takes: "'url'")
        try source(adds: "url=https://example.com/a title=A")
        try source("copy", waits: true, adds: "text=hola")
        try taker("reader", takes: "'text'")
        await openPanel()
        try await wait("the tab") { self.model.attachments.stack.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(tab))
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.menu?.selected, 1)

        FileManager.default.createFile(atPath: path("release"), contents: Data())
        try await wait("the copy") { self.model.attachments.stack.chips.count == 2 }

        XCTAssertEqual(model.menu?.selected, 1)
        XCTAssertEqual(model.attachments.stack.selectedChip?.spot, "tab")
    }

    func testTheActionsMenuOfAChipTargetsItsValue() async throws {
        try await openWithTab()
        XCTAssertTrue(model.handleKey(tab))

        XCTAssertEqual(model.menuTarget?.thing?.texts, ["https://example.com/a"])
    }
}
