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
        toasts.isShown ? toasts.front?.note.words : nil
    }

    private func show(_ words: String, kind: ToastKind = .confirm, spot: String = "", press: (@MainActor @Sendable () -> Void)? = nil) async throws {
        toasts.add(kind == .work ? .work(words) : ToastNote(words: words, kind: kind), spot: spot, press: press)
        try await wait("\(words) shows", until: { front == words })
    }

    private func pass(_ seconds: TimeInterval, sleeps: Int, due: TimeInterval? = nil) async throws {
        try await wait("\(sleeps) timers sleep, one due in \(due ?? seconds)", until: { clock.sleepCount == sleeps && clock.isSleeping(for: due ?? seconds) })
        clock.advance(by: seconds)
    }

    private func note(_ title: String, id: String) throws -> ToastNote {
        try ToastNote(.init(notice: .init(title: title, id: id)))
    }

    func testANewToastCutsInPlaceOfTheOthersWithNoFadeAndCountsThem() async throws {
        try await show("a")
        XCTAssertEqual(toasts.count, 1)

        toasts.add("b")
        XCTAssertTrue(toasts.isShown)
        XCTAssertEqual(toasts.front?.note.words, "b")
        try await wait("b shows", until: { front == "b" })

        XCTAssertEqual(toasts.front?.note.words, "b")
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
        XCTAssertFalse(toasts.queue.contains { $0.note.words == "0" })
    }

    func testAWorkToastStaysUntilTheNextToastOfItsSpot() async throws {
        try await show("working", kind: .work)
        try await wait("no timer sleeps", until: { clock.sleepCount == 0 })
        XCTAssertEqual(front, "working")
        try await show("other", spot: "a")

        try await show("done")

        XCTAssertEqual(front, "done")
        XCTAssertEqual(toasts.count, 2)
    }

    func testAnIdChangesAWaitingToastInPlace() async throws {
        toasts.add(try note("Uploading", id: "up"), spot: "s")
        try await wait("the upload shows", until: { front == "Uploading" })
        try await show("other")
        try await wait("the other toast's time starts", until: { clock.tolerances.count == 2 && clock.sleepCount == 1 })
        try await pass(4, sleeps: 1, due: 5)

        toasts.add(try note("Uploaded", id: "up"), spot: "s")

        XCTAssertEqual(toasts.queue.map(\.note.words), ["other", "Uploaded"])
        try await pass(1, sleeps: 1, due: 1)
        try await wait("the upload steps in", until: { front == "Uploaded" })
        try await pass(5, sleeps: 1, due: 5)
        try await wait("the upload ends", until: { front == nil })
    }

    func testAnIdRestartsTheTimeOfTheShownToast() async throws {
        toasts.add(try note("Uploading", id: "up"), spot: "s")
        try await wait("the upload shows", until: { front == "Uploading" })
        try await pass(4, sleeps: 1, due: 5)

        toasts.add(try note("Uploaded", id: "up"), spot: "s")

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
        toasts.add(try note("A", id: "up"), spot: "a")
        toasts.add(try note("B", id: "up"), spot: "b")

        try await wait("both wait", until: { front == "B" && toasts.count == 2 })
    }

    func testDropTakesTheToastOfTheIdAway() async throws {
        toasts.add(try note("Uploading", id: "up"), spot: "s")
        try await wait("the upload shows", until: { front == "Uploading" })

        toasts.drop("up", of: "s")

        XCTAssertNil(front)
    }

    func testAnIdShownAgainWhileTheSurfaceFadesShowsItAgain() async throws {
        toasts.add(try note("Uploading", id: "up"), spot: "s")
        try await wait("the upload shows", until: { front == "Uploading" })
        toasts.drop("up", of: "s")

        toasts.add(try note("Uploaded", id: "up"), spot: "s")

        try await wait("the new upload shows", until: { front == "Uploaded" })
        XCTAssertEqual(toasts.queue.map(\.note.words), ["Uploaded"])
        try await wait("only its own time runs, no fade", until: { clock.sleepCount == 1 && clock.isSleeping(for: 5) })
        XCTAssertEqual(window.putAways, 0)
    }

    func testHoverPausesTheTimerAndLeavingResumesItFromTheTimeLeft() async throws {
        try await show("a")
        try await show("b")

        try await pass(2, sleeps: 1, due: 5)
        toasts.pause()
        try await wait("no timer sleeps", until: { clock.sleepCount == 0 })
        XCTAssertEqual(toasts.countdown, .paused(left: 3))
        clock.advance(by: 60)
        XCTAssertEqual(toasts.count, 2)

        toasts.resume()
        try await pass(2, sleeps: 1, due: 3)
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

    func testAToastThatHoldsWorkRunsItWhenItsTimeOrItsOwnTimeEnds() async throws {
        var runs = 0
        toasts.add(ToastNote(words: "Wiping", fix: .wait), settle: { runs += 1 })
        try await wait("it shows", until: { front == "Wiping" })

        XCTAssertEqual(toasts.countdown, .running(until: clock.time.addingTimeInterval(Toasts.duration)))
        try await pass(Toasts.duration, sleeps: 1)
        try await wait("it leaves", until: { toasts.count == 0 })
        XCTAssertEqual(runs, 1)

        toasts.add(ToastNote(words: "Wiping", fix: .wait), lasts: 10, settle: { runs += 1 })
        try await wait("it shows", until: { front == "Wiping" })

        XCTAssertEqual(toasts.countdown, .running(until: clock.time.addingTimeInterval(10)))
        XCTAssertEqual(toasts.front?.lasts, 10)
        try await pass(10, sleeps: 1)
        try await wait("it leaves", until: { toasts.count == 0 })
        XCTAssertEqual(runs, 2)
    }

    func testTheEndOfTheLastToastHoldsWhileItFadesAndItLeavesOnTime() async throws {
        try await show("a")
        let countdown = try XCTUnwrap(toasts.countdown)

        try await pass(Toasts.duration, sleeps: 1)
        try await wait("it fades", until: { !toasts.isShown })

        XCTAssertEqual(toasts.countdown, countdown)
        XCTAssertLessThanOrEqual(try XCTUnwrap(clock.tolerances.first ?? nil), .milliseconds(50))
        try await pass(MotionTokens.fadeOut, sleeps: 1)
        try await wait("the window goes away", until: { window.putAways == 1 })
        XCTAssertNil(toasts.countdown)
    }

    func testAPressOfAToastThatHoldsWorkUndoesIt() async throws {
        var runs = 0
        toasts.add(ToastNote(words: "Wiping", fix: .wait), press: {}, settle: { runs += 1 })
        try await wait("it shows", until: { front == "Wiping" })

        toasts.press(try XCTUnwrap(toasts.queue.first).id)
        try await pass(MotionTokens.fadeOut, sleeps: 1)

        XCTAssertEqual(toasts.count, 0)
        XCTAssertEqual(runs, 0)
    }

    func testAToastThatHoldsWorkRunsItWhenItIsClosedOrDropped() async throws {
        var runs: [String] = []
        toasts.add(ToastNote(words: "first", fix: .wait), settle: { runs.append("first") })
        for index in 0..<Toasts.limit { toasts.add("\(index)") }
        toasts.add(ToastNote(words: "closed", fix: .wait), settle: { runs.append("closed") })

        toasts.dismiss(try XCTUnwrap(toasts.queue.first).id)

        XCTAssertEqual(runs, ["first", "closed"])
    }

    func testHoverStopsTheEndOfTheShownToastAndShowsWhileThePointerIsOverIt() async throws {
        try await show("a")
        XCTAssertEqual(toasts.countdown, .running(until: clock.time.addingTimeInterval(Toasts.duration)))
        XCTAssertFalse(toasts.isHovered)

        toasts.pause()

        XCTAssertEqual(toasts.countdown, .paused(left: Toasts.duration))
        XCTAssertTrue(toasts.isHovered)

        toasts.resume()
        XCTAssertFalse(toasts.isHovered)
    }

    func testDismissClosesTheToastWithoutRunningIt() async throws {
        var runs = 0
        try await show("a")
        try await show("working", kind: .work, press: { runs += 1 })

        toasts.dismiss(try XCTUnwrap(toasts.queue.first).id)

        XCTAssertEqual(runs, 0)
        XCTAssertEqual(front, "a")
        XCTAssertEqual(toasts.count, 1)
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
        let longer = toasts.frontSize.width
        try await show("a")

        XCTAssertLessThan(toasts.frontSize.width, longer)
    }

    func testTheFixKeyOfAnUndoSaysItUndoes() throws {
        let key = try XCTUnwrap(Shortcut(text: "cmd+shift+f"))

        toasts.add(ToastNote(words: "Openspot is hidden from the search.", fix: .unhide(SearchRow(spot: "apps", run: "app", title: "Openspot"))), press: {}, fixKey: key)

        XCTAssertEqual(toasts.queue.first?.lines.detail, "Press `\(key.label)` or click to undo it.")
    }

    func testAToastKeepsItsMarkAndItsCopyToo() {
        toasts.add(ToastNote(words: "Saved"), mark: .icon(.symbol("tray")))

        XCTAssertEqual(toasts.queue.first?.mark, .icon(.symbol("tray")))
        XCTAssertEqual(toasts.queue.first?.copy.mark, .icon(.symbol("tray")))
        XCTAssertEqual(window.measured.last?.mark, .icon(.symbol("tray")))
    }

    func testTheFixKeyPassesToTheNewestToastWithAFix() async throws {
        let key = try XCTUnwrap(Shortcut(text: "cmd+shift+f"))
        var fixes: [String] = []
        toasts.add(.failure("first", fix: .settings(.general)), press: { fixes.append("first") }, fixKey: key)
        toasts.add(.failure("second", fix: .settings(.general)), press: { fixes.append("second") }, fixKey: key)
        XCTAssertEqual(toasts.queue.first?.lines, ToastLines("second", detail: "Press `\(key.label)` to fix it."))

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
        toasts.add(.failure("failed", fix: .settings(.general)), press: { fixes += 1 }, fixKey: key)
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
