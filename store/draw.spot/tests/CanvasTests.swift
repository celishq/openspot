import AppKit
import XCTest

@MainActor
final class DrawCanvasTests: XCTestCase {
    private var folder: URL!
    private var window: NSWindow!
    private var studio: Studio!
    private var canvas: Canvas!
    private let board = FakeClipboard()
    private var failures: [String] = []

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
        failures = []
        canvas = Canvas(studio: studio, clipboard: Clipboard(command: board.answer)) { [unowned self] in failures.append($0) }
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

    func testCopiedFiguresPasteAsNewFiguresBesideThem() throws {
        canvas.copy(nil)
        canvas.paste(nil)

        XCTAssertEqual(studio.board.figures.count, 5)
        XCTAssertEqual(studio.selection.compactMap { studio.board[$0]?.frame.minX }.sorted(), [24, 324])
    }

    func testACutTakesTheFiguresOnlyWhenTheClipboardTookThem() throws {
        board.fails = true
        canvas.cut(nil)
        XCTAssertEqual(studio.board.figures.count, 3)
        XCTAssertEqual(failures, ["Draw didn't copy the figures. Openspot isn't running."])

        board.fails = false
        canvas.cut(nil)
        XCTAssertEqual(studio.board.figures.map(\.id), [between.id])
        XCTAssertEqual(failures.count, 1)
    }

    func testAFailedCallGivesTheLastLineOfItsErrors() {
        XCTAssertEqual(Clipboard.Refusal(errors: Data("a warning\nOpenspot isn't running.\n".utf8)).why, "Openspot isn't running.")
        XCTAssertEqual(Clipboard.Refusal(errors: Data()).why, "Try again.")
    }

    func testAPastedFileThatIsNoPictureSaysSo() throws {
        let file = folder.appendingPathComponent("notes.txt")
        try Data("words".utf8).write(to: file)
        board.printed = "file=\(file.path)\n"
        canvas.paste(nil)

        XCTAssertEqual(studio.board.figures.count, 3)
        XCTAssertEqual(failures, ["Draw cannot read notes.txt as a picture. Open it, copy the picture, then paste again."])
    }

    func testCopiedWordsPasteAsAText() throws {
        board.printed = "text=two\\nlines\napp=com.apple.Notes\n"
        canvas.paste(nil)

        XCTAssertEqual(studio.board.figures.last?.kind, .text)
        XCTAssertEqual(studio.board.figures.last?.text, "two\nlines")
    }

    func testACopiedPicturePastesFromTheFileThatOpenspotSaved() throws {
        let picture = folder.appendingPathComponent("Copied image.png")
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 4, pixelsHigh: 4, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: picture)
        board.printed = "file=\(picture.path)\ntitle=Copied image\n"
        canvas.paste(nil)

        XCTAssertEqual(studio.board.figures.count, 4)
        XCTAssertEqual(studio.board.figures.last?.kind, .image)
    }

    func testTheFieldOfAFigureCopiesAndPastesItsWords() throws {
        let field = Words(clipboard: Clipboard(command: board.answer))
        field.string = "one two"
        field.setSelectedRange(NSRange(location: 0, length: 3))
        field.copy(nil)
        XCTAssertEqual(board.copied, "one")

        board.printed = "text=three\n"
        field.paste(nil)
        XCTAssertEqual(field.string, "three two")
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

/// A clipboard that keeps what `openspot clipboard copy` gives it, and prints it as `openspot clipboard read --blocks` does.
private final class FakeClipboard {
    var fails = false
    var printed = ""
    private(set) var copied = ""

    func answer(_ words: [String], _ input: Data) throws -> Data {
        guard !fails else { throw Clipboard.Refusal(errors: Data("Openspot isn't running.\n".utf8)) }
        if words[1] == "copy" {
            copied = String(decoding: input, as: UTF8.self)
            printed = "text=\(Call.written(copied))\n"
            return Data()
        }
        return Data(printed.utf8)
    }
}
