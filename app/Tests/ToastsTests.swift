import XCTest
@testable import OpenspotCore

@MainActor
final class ToastsTests: XCTestCase {
    private var clock: FakeClock!
    private var window: FakeToastWindow!
    private var toasts: Toasts!

    override func setUp() async throws {
        clock = FakeClock()
        window = FakeToastWindow()
        toasts = Toasts(clock: clock.value)
        toasts.window = window
    }

    private var front: String? {
        toasts.isShown ? toasts.front?.words : nil
    }

    private func show(_ words: String, kind: ToastKind = .confirm, spot: String = "", press: (@MainActor @Sendable () -> Void)? = nil) async throws {
        toasts.add(kind == .work ? .work(words) : ToastNote(words: words, kind: kind), spot: spot, press: press)
        try await wait("\(words) shows", until: { front == words })
    }

    private func pass(_ seconds: TimeInterval, sleeps: Int, due: TimeInterval? = nil) async throws {
        try await wait("\(sleeps) timers sleep, one due in \(due ?? seconds)", until: { clock.sleepCount == sleeps && clock.isSleeping(for: due ?? seconds) })
        clock.advance(by: seconds)
    }

    private func note(_ blocks: String) throws -> ToastNote {
        try ToastNote(.init(view: blocks))
    }

    func testANewToastShowsInPlaceOfTheOthersAndCountsThem() async throws {
        try await show("a")
        XCTAssertEqual(toasts.count, 1)

        try await show("b")

        XCTAssertEqual(toasts.front?.words, "b")
        XCTAssertEqual(toasts.count, 2)
        XCTAssertEqual(window.fronts, 1)
    }

    func testTheNextToastStepsInWhenTheShownOneLeaves() async throws {
        try await show("a")
        try await show("b")

        toasts.press(try XCTUnwrap(toasts.queue.first).id)

        XCTAssertEqual(front, "a")
        XCTAssertEqual(toasts.count, 1)
    }

    func testTheWindowReachesTheHeightOfEachToastItShows() async throws {
        try await show("a")
        try await show("b")

        XCTAssertEqual(window.reached, [40, 40])
        XCTAssertEqual(toasts.frontSize.height, 40)
    }

    func testAToastPastTheLimitDropsTheOldest() async throws {
        for index in 0...Toasts.limit { try await show("\(index)") }

        XCTAssertEqual(front, "\(Toasts.limit)")
        XCTAssertEqual(toasts.queue.count, Toasts.limit)
        XCTAssertEqual(toasts.count, Toasts.limit)
        XCTAssertFalse(toasts.queue.contains { $0.words == "0" })
    }

    func testANewToastCutsInWithNoFade() async throws {
        try await show("a")

        toasts.add("b")

        XCTAssertTrue(toasts.isShown)
        XCTAssertEqual(toasts.front?.words, "b")
    }

    func testAWorkToastGivesWayToTheNextToastOfItsSpot() async throws {
        try await show("working", kind: .work)
        try await show("other", spot: "a")

        try await show("done")

        XCTAssertEqual(front, "done")
        XCTAssertEqual(toasts.count, 2)
    }

    func testAnIdChangesAWaitingToastInPlace() async throws {
        toasts.add(try note("toast=up\ntitle=Uploading\n"), spot: "s")
        try await wait("the upload shows", until: { front == "Uploading" })
        try await show("other")
        try await wait("the other toast's time starts", until: { clock.tolerances.count == 2 && clock.sleepCount == 1 })
        try await pass(4, sleeps: 1, due: 5)

        toasts.add(try note("toast=up\ntitle=Uploaded\n"), spot: "s")

        XCTAssertEqual(toasts.queue.map(\.words), ["other", "Uploaded"])
        try await pass(1, sleeps: 1, due: 1)
        try await wait("the upload steps in", until: { front == "Uploaded" })
        try await pass(5, sleeps: 1, due: 5)
        try await wait("the upload ends", until: { front == nil })
    }

    func testAnIdRestartsTheTimeOfTheShownToast() async throws {
        toasts.add(try note("toast=up\ntitle=Uploading\n"), spot: "s")
        try await wait("the upload shows", until: { front == "Uploading" })
        try await pass(4, sleeps: 1, due: 5)

        toasts.add(try note("toast=up\ntitle=Uploaded\n"), spot: "s")

        try await wait("its time starts again", until: { clock.sleepCount == 1 && clock.isSleeping(for: 5) })
    }

    func testAWaitingToastsTimeStartsWhenItShows() async throws {
        try await show("a")
        try await pass(3, sleeps: 1, due: 5)
        try await show("b")
        try await wait("only the shown toast's time runs", until: { clock.sleepCount == 1 && clock.isSleeping(for: 5) })

        clock.advance(by: 5)

        try await wait("a steps in", until: { front == "a" })
        try await wait("a has its whole time", until: { clock.isSleeping(for: 5) })
    }

    func testTheSameIdOfAnotherSpotIsAnotherToast() async throws {
        toasts.add(try note("toast=up\ntitle=A\n"), spot: "a")
        toasts.add(try note("toast=up\ntitle=B\n"), spot: "b")

        try await wait("both wait", until: { front == "B" && toasts.count == 2 })
    }

    func testDropTakesTheToastOfTheIdAway() async throws {
        toasts.add(try note("toast=up\ntitle=Uploading\n"), spot: "s")
        try await wait("the upload shows", until: { front == "Uploading" })

        toasts.drop("up", of: "s")

        XCTAssertNil(front)
    }

    func testAnIdShownAgainWhileTheSurfaceFadesShowsItAgain() async throws {
        toasts.add(try note("toast=up\ntitle=Uploading\n"), spot: "s")
        try await wait("the upload shows", until: { front == "Uploading" })
        toasts.drop("up", of: "s")

        toasts.add(try note("toast=up\ntitle=Uploaded\n"), spot: "s")

        try await wait("the new upload shows", until: { front == "Uploaded" })
        XCTAssertEqual(toasts.queue.map(\.words), ["Uploaded"])
        try await wait("only its own time runs, no fade", until: { clock.sleepCount == 1 && clock.isSleeping(for: 5) })
        XCTAssertEqual(window.putAways, 0)
    }

    func testAWorkToastStaysUntilTheNextToastOfItsSpot() async throws {
        try await show("working", kind: .work)

        try await wait("no timer sleeps", until: { clock.sleepCount == 0 })
        XCTAssertEqual(front, "working")
    }

    func testHoverHoldsEveryTimerAndExpiryResumesAfter() async throws {
        try await show("a")
        try await show("b")

        toasts.hold(true)
        try await wait("no timer sleeps", until: { clock.sleepCount == 0 })
        clock.advance(by: 60)
        XCTAssertEqual(toasts.count, 2)

        toasts.hold(false)
        try await pass(4, sleeps: 1, due: 5)
        XCTAssertEqual(toasts.count, 2)
        try await pass(1, sleeps: 1, due: 1)
        try await wait("the next steps in", until: { front == "a" })
    }

    func testAPressRunsWhatItDoesAndClosesTheToast() async throws {
        var runs = 0
        try await show("a", press: { runs += 1 })
        let toast = try XCTUnwrap(toasts.queue.first)

        toasts.press(toast.id)

        XCTAssertEqual(runs, 1)
        XCTAssertNil(front)
        try await pass(MotionTokens.fadeOut, sleeps: 1)
        try await wait("the window goes away", until: { window.putAways == 1 })
        XCTAssertEqual(toasts.queue.count, 0)
    }

    func testTheLeadFollowsTheNewestShownToast() async throws {
        try await show("saved")
        XCTAssertEqual(toasts.leadKind, .confirm)
        try await show("failed", kind: .failure)
        XCTAssertEqual(toasts.leadKind, .failure)

        toasts.press(try XCTUnwrap(toasts.queue.first).id)

        XCTAssertEqual(toasts.leadKind, .confirm)
    }

    func testTheSurfaceTakesTheSizeOfTheShownToast() async throws {
        try await show("longer words")
        try await show("a")

        XCTAssertEqual(toasts.frontSize.width, 101)
    }

    func testTheFixKeyOfAnUndoSaysItUndoes() throws {
        let key = try XCTUnwrap(Shortcut(text: "cmd+shift+f"))

        toasts.add(ToastNote(words: "Openspot is hidden from the search.", fix: .unhide(HiddenRow(spot: "apps", run: "app", title: "Openspot"))), press: {}, fixKey: key)

        XCTAssertEqual(toasts.queue.first?.words, "Openspot is hidden from the search. Press `\(key.label)` to undo it.")
    }

    func testTheFirstSentenceIsTheTitleAndTheRestTheDetail() {
        toasts.add(ToastNote(words: "Copied, but Openspot cannot paste. Press `⌘V`, or allow Openspot in Accessibility."))

        XCTAssertEqual(toasts.queue.first?.title, "Copied, but Openspot cannot paste.")
        XCTAssertEqual(toasts.queue.first?.detail, "Press `⌘V`, or allow Openspot in Accessibility.")
    }

    func testASentenceInsideAKeyStaysInTheTitle() {
        toasts.add(ToastNote(words: "Saved `a. b.txt` to Downloads."))

        XCTAssertEqual(toasts.queue.first?.title, "Saved `a. b.txt` to Downloads.")
        XCTAssertEqual(toasts.queue.first?.detail, "")
    }

    func testAGivenDetailKeepsTheWordsWholeAsTheTitle() throws {
        toasts.add(try note("toast=up\ntitle=Uploaded. All of them\ndetail=3 files\n"))

        XCTAssertEqual(toasts.queue.first?.title, "Uploaded. All of them")
        XCTAssertEqual(toasts.queue.first?.detail, "3 files")
    }

    func testTheFixKeyGoesToTheDetail() throws {
        let key = try XCTUnwrap(Shortcut(text: "cmd+shift+f"))

        toasts.add(ToastNote(words: "Openspot is hidden from the search.", fix: .unhide(HiddenRow(spot: "apps", run: "app", title: "Openspot"))), press: {}, fixKey: key)

        XCTAssertEqual(toasts.queue.first?.title, "Openspot is hidden from the search.")
        XCTAssertEqual(toasts.queue.first?.detail, "Press `\(key.label)` to undo it.")
    }

    func testAToastKeepsItsIconAndItsCopyToo() {
        toasts.add(ToastNote(words: "Saved"), icon: .symbol("tray"))

        XCTAssertEqual(toasts.queue.first?.icon, .symbol("tray"))
        XCTAssertEqual(toasts.queue.first?.copy.icon, .symbol("tray"))
        XCTAssertEqual(window.measured.last?.icon, .symbol("tray"))
    }

    func testTheFixKeyPassesToTheNewestToastWithAFix() async throws {
        let key = try XCTUnwrap(Shortcut(text: "cmd+shift+f"))
        var fixes: [String] = []
        toasts.add(.failure("first"), press: { fixes.append("first") }, fixKey: key)
        toasts.add(.failure("second"), press: { fixes.append("second") }, fixKey: key)
        XCTAssertEqual(toasts.queue.first?.words, "second Press `\(key.label)` to fix it.")

        window.fixPress?()
        window.fixPress?()

        XCTAssertEqual(fixes, ["second", "first"])
    }

    func testEachTimerOfAToastSleepsWithATolerance() async throws {
        try await show("Saved")

        XCTAssertFalse(clock.tolerances.isEmpty)
        XCTAssertFalse(clock.tolerances.contains(nil))
    }

    func testAToastThatCoversAFailureTakesItsFixKeyUntilItLeaves() async throws {
        let key = try XCTUnwrap(Shortcut(text: "cmd+shift+f"))
        var fixes = 0
        toasts.add(.failure("failed"), press: { fixes += 1 }, fixKey: key)
        try await wait("the failure shows", until: { front?.hasPrefix("failed") == true })
        XCTAssertNotNil(window.fixPress)

        try await show("ok")
        XCTAssertNil(window.fixPress)

        toasts.press(try XCTUnwrap(toasts.queue.first).id)
        try await wait("the failure steps in with its key", until: { window.fixPress != nil })
        window.fixPress?()
        XCTAssertEqual(fixes, 1)
    }
}
