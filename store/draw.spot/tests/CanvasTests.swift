import AppKit
import XCTest

@MainActor
final class DrawCanvasTests: XCTestCase {
    private var folder: URL!
    private var window: NSWindow!
    private var studio: Studio!
    private var canvas: Canvas!

    private let near = Figure(kind: .shape, points: [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 60)])
    private let far = Figure(kind: .shape, points: [CGPoint(x: 300, y: 200), CGPoint(x: 400, y: 260)])
    private let between = Figure(kind: .shape, points: [CGPoint(x: 180, y: 100), CGPoint(x: 220, y: 140)])
    private let gap = CGPoint(x: 260, y: 40)
    private let outside = CGPoint(x: 500, y: 40)

    override func setUp() async throws {
        folder = try emptyFolder()
        let file = folder.appendingPathComponent("plan.json")
        try Board(title: "Plan", figures: [near, between, far]).save(to: file)
        studio = try XCTUnwrap(Studio(file: file))
        canvas = Canvas(studio: studio)
        window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 900, height: 700), styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = canvas
        canvas.fit()
        studio.tool = .select
        studio.selection = [near.id, far.id]
    }

    override func tearDown() async throws {
        window.close()
        Saves.shared.wait()
        try? FileManager.default.removeItem(at: folder)
    }

    private func send(_ type: NSEvent.EventType, at point: CGPoint, flags: NSEvent.ModifierFlags = []) throws {
        let event = try XCTUnwrap(NSEvent.mouseEvent(
            with: type, location: canvas.convert(canvas.view(point), to: nil), modifierFlags: flags, timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        switch type {
        case .leftMouseDown: canvas.mouseDown(with: event)
        case .leftMouseDragged: canvas.mouseDragged(with: event)
        default: canvas.mouseUp(with: event)
        }
    }

    private func drag(from start: CGPoint, by delta: CGPoint, flags: NSEvent.ModifierFlags = []) throws {
        try send(.leftMouseDown, at: start, flags: flags)
        try send(.leftMouseDragged, at: start + delta, flags: flags)
        try send(.leftMouseUp, at: start + delta, flags: flags)
    }

    private func assertMoved(_ figure: Figure, by delta: CGPoint, line: UInt = #line) throws {
        let now = try XCTUnwrap(studio.board[figure.id], line: line).frame.origin
        XCTAssertEqual(now.x, figure.frame.minX + delta.x, accuracy: 0.01, line: line)
        XCTAssertEqual(now.y, figure.frame.minY + delta.y, accuracy: 0.01, line: line)
    }

    func testADragFromAGapInTheSelectionMovesAllOfItInOneStep() throws {
        try drag(from: gap, by: CGPoint(x: 50, y: 30))

        try assertMoved(near, by: CGPoint(x: 50, y: 30))
        try assertMoved(far, by: CGPoint(x: 50, y: 30))
        try assertMoved(between, by: .zero)
        XCTAssertEqual(studio.selection, [near.id, far.id])

        studio.undo()
        try assertMoved(near, by: .zero)
        try assertMoved(far, by: .zero)
    }

    func testADragFromAnotherFigureInsideTheSelectionMovesTheSelection() throws {
        try drag(from: CGPoint(x: 200, y: 120), by: CGPoint(x: 50, y: 30))

        try assertMoved(near, by: CGPoint(x: 50, y: 30))
        try assertMoved(far, by: CGPoint(x: 50, y: 30))
        try assertMoved(between, by: .zero)
        XCTAssertEqual(studio.selection, [near.id, far.id])
    }

    func testPastedCopiesMoveFromAGapBetweenThem() throws {
        canvas.duplicate(nil)
        let copies = studio.selection
        try drag(from: gap, by: CGPoint(x: 50, y: 30))

        XCTAssertEqual(studio.selection, copies)
        XCTAssertEqual(copies.compactMap { studio.board[$0]?.frame.minX }.sorted(), [74, 374])
        try assertMoved(near, by: .zero)
    }

    func testAClickInAGapOfTheSelectionSelectsNothing() throws {
        try drag(from: gap, by: .zero)

        XCTAssertEqual(studio.selection, [])
        XCTAssertFalse(studio.canUndo)
    }

    func testAClickThatShakesALittleIsStillAClick() throws {
        try drag(from: gap, by: CGPoint(x: 1 / studio.zoom, y: 0))

        XCTAssertEqual(studio.selection, [])
        try assertMoved(near, by: .zero)
    }

    func testAClickOnAnotherFigureInsideTheSelectionSelectsIt() throws {
        try drag(from: CGPoint(x: 200, y: 120), by: .zero)

        XCTAssertEqual(studio.selection, [between.id])
    }

    func testADragFromOutsideTheSelectionDrawsAMarquee() throws {
        try drag(from: outside, by: CGPoint(x: 20, y: 20))

        XCTAssertEqual(studio.selection, [])
        try assertMoved(near, by: .zero)
    }

    func testAShiftDragInsideTheSelectionAddsToIt() throws {
        try drag(from: gap, by: CGPoint(x: -60, y: 80), flags: .shift)

        XCTAssertEqual(studio.selection, [near.id, between.id, far.id])
        try assertMoved(near, by: .zero)
    }
}
