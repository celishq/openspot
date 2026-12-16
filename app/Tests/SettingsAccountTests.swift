import XCTest
@testable import OpenspotCore

@MainActor
final class SettingsAccountTests: PanelCase {
    private let phrase = DemoAccount.alice.phrase

    override var trash: @Sendable (URL) throws -> Void {
        let bin = folder.appendingPathComponent("trash", isDirectory: true)
        return { file in
            try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: file, to: bin.appendingPathComponent(file.lastPathComponent))
        }
    }

    private var book: SettingsBook {
        model.settingsBook
    }

    private var store: AccountStore {
        model.files.account
    }

    func testTheWordsShowAfterTouchIDAndTwoRightPicksBackThemUp() async throws {
        let key = try store.keyMadeOnce()
        let all = try XCTUnwrap(key.words)

        let shown = await book.words()
        let offered = book.choices(at: [2, 7])
        let wrong = await book.confirm([2, 7], [all[1], all[1] == "zoo" ? "abandon" : "zoo"])
        let right = await book.confirm([2, 7], [all[1], all[6]])

        XCTAssertEqual(shown.words, all)
        XCTAssertNil(shown.failure)
        XCTAssertEqual(offered.count, 2)
        XCTAssertTrue(offered[0].contains(all[1]))
        XCTAssertEqual(wrong, "One of these words is wrong. Look at your words again.")
        XCTAssertNil(right)
        XCTAssertTrue(try store.record()?.isBackedUp == true)
        XCTAssertEqual(host.asked, ["show your account words", "check your account words", "check your account words"])
    }

    func testNoWordShowsWhenTouchIDFails() async throws {
        _ = try store.keyMadeOnce()
        host.allowsActs = false

        let shown = await book.words()

        XCTAssertEqual(shown.words, [])
        XCTAssertEqual(shown.failure, "Touch ID didn't pass, so Openspot showed no words.")
    }

    func testTheWordsSayWhatIsWrongAsTheyAreTypedThenSignIn() async throws {
        takeCalls()
        await book.read()
        XCTAssertNil(book.remark(of: ""))
        XCTAssertEqual(book.remark(of: "abandon ab"), Remark("Did you mean abandon?", symbol: "questionmark.circle"))
        XCTAssertEqual(book.remark(of: "abandon qqq "), Remark("qqq isn't a recovery word", symbol: "exclamationmark.triangle", tone: .bad))
        XCTAssertEqual(book.remark(of: "abandon "), Remark("1 of 12"))
        XCTAssertEqual(book.remark(of: phrase)?.text, "Signs in as")
        XCTAssertNotNil(book.remark(of: phrase)?.detail)

        let failure = await book.signIn(phrase)

        XCTAssertNil(failure)
        XCTAssertEqual(try store.key()?.words?.joined(separator: " "), phrase)
        XCTAssertEqual(book.remark(of: phrase)?.text, "Replaces the account on this Mac")
    }

    func testTheWholeFlowLeavesNoWordInAToastOrAFact() async throws {
        takeCalls()
        await book.read()

        await book.makeAccount(handle: "tony")
        let all = await book.words().words
        _ = await book.confirm([3, 9], [all[2], all[8]])
        await book.signOut()
        _ = await book.signIn(phrase)
        host.allowsActs = false
        _ = await book.words()
        await book.signOut()

        XCTAssertEqual(try store.key()?.words?.joined(separator: " "), phrase)
        let reached = model.toasts.queue.map(\.note.words) + ["\(String(describing: book.account))", "\(book.rows.all)"]
        for said in reached {
            XCTAssertFalse(said.contains("abandon"), said)
        }
    }

    func testTheAccountSaysTheMonthItWasMadeAndADraftKeyBecomesTheAccount() async throws {
        let draft = try XCTUnwrap(book.draft())
        await draft.prepare()
        draft.type("Tony P")
        XCTAssertEqual(draft.handle, "tonyp")
        await draft.checkHandle()
        XCTAssertEqual(draft.remark, Remark("Available", symbol: "checkmark.circle.fill", tone: .good))

        let made = await draft.create()

        XCTAssertTrue(made)
        XCTAssertEqual(try store.key(), draft.key)
        XCTAssertEqual(try store.record()?.handle, "tonyp")
        XCTAssertEqual(AccountStatus(id: nil, npub: "", handle: nil, since: "2026-12-05").sinceLine, "Since December 2026")
        XCTAssertNil(AccountStatus(id: nil, npub: "", handle: nil, since: nil).sinceLine)
    }

    func testAChangeOfTheChopShowsAtOnceAndIsKeptInTheFolderOfTheAccount() async throws {
        takeCalls()
        await book.read()
        await book.makeAccount(handle: "tony")
        let account = try XCTUnwrap(book.account?.id)
        let chop = try XCTUnwrap(book.author?.chop).with(relief: .pressed, depth: 2, finish: .sheen, shine: 0.5)

        book.chop.keep(chop)

        XCTAssertEqual(book.author?.chop, chop)
        await book.chop.written()
        XCTAssertEqual(model.files.chop(of: account).read(), chop)
        await book.read()
        XCTAssertEqual(book.author?.chop, chop)
    }

    func testADraftOfTheChopShowsWhileALevelMovesAndIsKeptWhenItSettles() async throws {
        takeCalls()
        await book.read()
        await book.makeAccount(handle: "tony")
        let kept = try XCTUnwrap(book.author?.chop)

        book.chop.move(to: kept.with(depth: 2))
        XCTAssertEqual(book.chop.draft?.depth, 2)
        XCTAssertEqual(book.author?.chop.depth, 1)

        book.chop.settle()
        XCTAssertNil(book.chop.draft)
        XCTAssertEqual(book.author?.chop.depth, 2)
        await book.chop.written()
    }

    func testChangesOfTheChopMadeAtOnceAreAllKeptInTheirOrder() async throws {
        takeCalls()
        await book.read()
        await book.makeAccount(handle: "tony")
        let account = try XCTUnwrap(book.account?.id)
        let files = try temporaryFolder()
        let shape = files.appendingPathComponent("star.svg")
        let relief = files.appendingPathComponent("mark.svg")
        for file in [shape, relief] { try "<svg/>".write(to: file, atomically: true, encoding: .utf8) }
        let chop = try XCTUnwrap(book.author?.chop)

        book.chop.place(shape, as: .shape)
        book.chop.keep(chop.with(depth: 2))
        book.chop.place(relief, as: .relief)
        book.chop.remove(.shape)
        await book.chop.written()

        XCTAssertEqual(book.author?.chop, model.files.chop(of: account).read())
        XCTAssertEqual(book.author?.chop.depth, 2)
        XCTAssertEqual(book.author?.chop.files.keys.map(\.self), [.relief])
    }

    func testALevelNeverShowsItsOldValueAgainWhileAnEarlierFileIsWritten() async throws {
        takeCalls()
        await book.read()
        await book.makeAccount(handle: "tony")
        let shape = try temporaryFolder().appendingPathComponent("star.svg")
        try "<svg/>".write(to: shape, atomically: true, encoding: .utf8)
        let chop = try XCTUnwrap(book.author?.chop)

        book.chop.place(shape, as: .shape)
        book.chop.keep(chop.with(depth: 2))
        let shown = Shown(book)
        await book.chop.written()

        XCTAssertNotNil(book.author?.chop.files[.shape])
        XCTAssertEqual(Set(shown.depths + [book.author?.chop.depth]), [2])
    }

    @MainActor
    private final class Shown {
        private(set) var depths: [Double?] = []
        private let book: SettingsBook

        init(_ book: SettingsBook) {
            self.book = book
            watch()
        }

        private func watch() {
            let depth = withObservationTracking { book.author?.chop.depth } onChange: { [weak self] in
                MainActor.assumeIsolated { self?.watch() }
            }
            depths.append(depth)
        }
    }

    func testAFilePlacedAsALayerOfTheChopShowsInTheChopAndAWrongOneSaysWhy() async throws {
        takeCalls()
        await book.read()
        await book.makeAccount(handle: "tony")
        let account = try XCTUnwrap(book.account?.id)
        let files = try temporaryFolder()
        let shape = files.appendingPathComponent("star.svg")
        try "<svg/>".write(to: shape, atomically: true, encoding: .utf8)

        book.chop.place(shape, as: .shape)
        await book.chop.written()

        XCTAssertEqual(book.author?.chop.files[.shape]?.path, model.files.chop(of: account).url.appendingPathComponent("shape.svg").path)

        book.chop.place(shape, as: .body)
        await book.chop.written()

        XCTAssertNil(book.author?.chop.files[.body])
        XCTAssertEqual(model.toasts.queue.last?.note.words, "The body takes a picture.")
    }

    func testARemovedLayerOfTheChopGoesToTheTrashOfTheApp() async throws {
        takeCalls()
        await book.read()
        await book.makeAccount(handle: "tony")
        let shape = try temporaryFolder().appendingPathComponent("star.svg")
        try "<svg/>".write(to: shape, atomically: true, encoding: .utf8)
        book.chop.place(shape, as: .shape)
        await book.chop.written()

        book.chop.remove(.shape)
        await book.chop.written()

        XCTAssertNil(book.author?.chop.files[.shape])
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("trash/shape.svg").path))
    }
}
