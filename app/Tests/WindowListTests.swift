import XCTest
@testable import OpenspotCore

final class WindowListTests: XCTestCase {
    private struct Windows: MacWindows {
        func frame() async throws -> WindowFrame { WindowFrame(window: .zero, area: .zero) }
        func move(_ move: WindowMove) async throws {}

        func list(of app: String?) async throws -> [MacWindow] {
            if app == "locked" { throw SpotError.fault("Openspot cannot read your windows while the screen is locked.") }
            let all = [MacWindow(id: 48, app: "a.one", title: "Apple", state: .shown), MacWindow(id: 61, app: "a.two", state: .elsewhere)]
            return all.filter { app == nil || $0.app == app }
        }
    }

    private func answer(_ arguments: [String]) async throws -> CommandAnswer {
        try await XCTUnwrap(CommandAPI(mac: Mac(windows: Windows()), places: .test([:])).work(for: .test(arguments)))()
    }

    private func open(_ seen: [WindowSight.Seen], elsewhere: [UInt32] = [], isHidden: Bool = false, after past: WindowPast = WindowPast()) -> [MacWindow] {
        WindowSight(app: "a.one", isHidden: isHidden, seen: seen, elsewhere: elsewhere).open(after: past)
    }

    private func seen(_ id: UInt32, minimized: Bool = false, kind: WindowKind = .window) -> WindowSight.Seen {
        WindowSight.Seen(id: id, title: "W\(id)", isMinimized: minimized, kind: kind)
    }

    func testTheListPrintsABlockForEachWindowOfTheAppOrOfEachApp() async throws {
        let each = try await answer(["window", "list"])
        let one = try await answer(["window", "list", "a.two"])
        let none = try await answer(["window", "list", "a.closed"])

        XCTAssertEqual(each.output, "item=48\napp=a.one\ntitle=Apple\nstate=shown\n\nitem=61\napp=a.two\nstate=elsewhere\n\n")
        XCTAssertEqual(one.output, "item=61\napp=a.two\nstate=elsewhere\n\n")
        XCTAssertEqual(none, CommandAnswer())
    }

    func testAListThatCannotBeReadFailsAndPrintsNoWindow() async throws {
        let answer = try await answer(["window", "list", "locked"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.output, "")
    }

    func testAnEmptyAppIsNoList() {
        XCTAssertEqual(CommandLineCall(arguments: ["window", "list", ""])?.isFault, true)
    }

    func testAWindowIsShownMinimizedOrHidden() {
        XCTAssertEqual(open([seen(1), seen(2, minimized: true)]).map(\.state), [.shown, .minimized])
        XCTAssertEqual(open([seen(1), seen(2, minimized: true)], isHidden: true).map(\.state), [.hidden, .minimized])
    }

    func testAFloatingPanelIsNoWindowAndAWindowOfAnUnclearKindIsOne() {
        XCTAssertEqual(open([seen(1, kind: .other), seen(2, kind: .unclear)]).map(\.id), [2])
    }

    func testAWindowOfAnotherSpaceIsElsewhereWithNoTitle() {
        XCTAssertEqual(open([seen(1)], elsewhere: [1, 7]), [MacWindow(id: 1, app: "a.one", title: "W1", state: .shown), MacWindow(id: 7, app: "a.one", state: .elsewhere)])
    }

    func testAWindowOfAnotherSpaceThatClosedIsGoneUntilItOpensAgain() {
        var past = WindowPast()
        past.closed(7)
        XCTAssertEqual(open([], elsewhere: [7], after: past), [])

        past.opened(7, kind: .window)
        XCTAssertEqual(open([], elsewhere: [7], after: past).map(\.id), [7])
    }

    func testAPanelOfAnotherSpaceThatWasSeenIsNoWindow() {
        var past = WindowPast()
        past.opened(7, kind: .other)

        XCTAssertEqual(open([], elsewhere: [7, 8], after: past).map(\.id), [8])
    }

    func testThePastForgetsAWindowThatTheSystemDropped() {
        var past = WindowPast()
        past.closed(7)
        past.closed(8)

        past.keep(only: [8])

        XCTAssertEqual(open([], elsewhere: [7, 8], after: past).map(\.id), [7])
    }

    func testTheKindOfAWindowComesFromItsRoleAndSubrole() {
        XCTAssertEqual(WindowKind(role: "AXWindow", subrole: "AXStandardWindow"), .window)
        XCTAssertEqual(WindowKind(role: "AXWindow", subrole: "AXDialog"), .window)
        XCTAssertEqual(WindowKind(role: "AXWindow", subrole: "AXSystemFloatingWindow"), .other)
        XCTAssertEqual(WindowKind(role: "AXScrollArea", subrole: "AXDesktop"), .other)
        XCTAssertEqual(WindowKind(role: "AXApplication", subrole: nil), .unclear)
    }
}
