import SwiftUI
import XCTest

final class NoteTests: XCTestCase {
    private func sheet(_ words: String...) -> Sheet {
        Sheet(made: Date(timeIntervalSince1970: 1_798_000_000), todos: words.map { Todo(text: $0) } + [Todo()])
    }

    func testItsDateNamesItInTheLanguageOfThePerson() {
        XCTAssertTrue(sheet().date(in: Locale(identifier: "uk")).hasSuffix("грудня"))
        XCTAssertTrue(sheet().date(in: Locale(identifier: "en_GB")).hasSuffix("December"))
        XCTAssertEqual(sheet().date(in: Locale(identifier: "uk")).first?.isUppercase, true)
    }

    func testASheetKeepsTheDateItWasMadeOnAfterItIsSavedAndRead() throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("sheets.json")
        let old = Sheet(made: Date(timeIntervalSinceNow: -40 * 86400), todos: [Todo(text: "Milk")])
        try Sheets(all: [old]).save(to: file)

        let read = try XCTUnwrap(Sheets.read(file).all.first)

        XCTAssertEqual(read.date(), old.date())
        XCTAssertNotEqual(read.date(), Sheet(made: Date()).date())
    }

    func testWritingOnTheLastLineLeavesABlankOneAfterIt() {
        var sheet = sheet()
        XCTAssertNil(sheet.write("Milk", in: sheet.todos[0].id))
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", ""])
    }

    func testPastedLinesBecomeLinesAndTheLastTakesTheCaret() {
        var sheet = sheet("Milk")
        let next = sheet.write("Milk\n\n  Bread\nTea", in: sheet.todos[0].id)
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", "Bread", "Tea", ""])
        XCTAssertEqual(next, sheet.todos[2].id)
    }

    func testReturnOpensOneBlankLineAndNoSecondOne() {
        var sheet = sheet("Milk", "Bread")
        let next = sheet.next(after: sheet.todos[0].id)
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", "", "Bread", ""])
        XCTAssertEqual(next, sheet.todos[1].id)
        XCTAssertEqual(sheet.next(after: sheet.todos[0].id), next)
        XCTAssertNil(sheet.next(after: sheet.todos[1].id))
    }

    func testRemovingALineGivesTheOneBeforeIt() {
        var sheet = sheet("Milk", "Bread", "Tea")
        sheet.tick(sheet.todos[1].id)
        XCTAssertEqual(sheet.remove(sheet.todos[2].id), sheet.todos[1].id)
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", "Bread", ""])
    }

    func testADoneLineStaysDoneAsThePersonRewritesItAndTheLineAfterItIsOpen() {
        var sheet = sheet("Milk")
        sheet.tick(sheet.todos[0].id)
        _ = sheet.write("Milk and bread", in: sheet.todos[0].id)
        XCTAssertEqual(sheet.todos.map(\.done), [true, false])
        sheet.todos.removeLast()
        _ = sheet.write("", in: sheet.todos[0].id)
        XCTAssertEqual(sheet.todos.map(\.done), [true, false])
        sheet.tidy()
        XCTAssertEqual(sheet.todos.map(\.done), [false])
    }

    func testABlankLineTakesNoTickAndLeavesWhenThePersonDoes() {
        var sheet = sheet("Milk", " ", "Bread")
        sheet.tick(sheet.todos[1].id)
        XCTAssertEqual(sheet.doneCount, 0)
        sheet.tidy()
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", "Bread", ""])
    }

    func testAPileReadsAsItWasSavedAndAnUnreadableOneIsKeptAside() throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("sheets.json")
        XCTAssertEqual(Sheets.read(file), Sheets())
        let sheets = Sheets(all: [sheet("Milk")])
        try sheets.save(to: file)
        XCTAssertEqual(Sheets.read(file), sheets)
        try Data("{".utf8).write(to: file)
        XCTAssertEqual(Sheets.read(file), Sheets())
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("sheets.unread.json"), encoding: .utf8), "{")
    }

    func testSheetsFillTheScreenFromTheTopRightWithNoOverlap() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800), size = CGSize(width: 260, height: 300)
        var taken: [CGRect] = []
        for _ in 0..<6 {
            let corner = Spread.place(for: size, on: screen, beside: taken)
            let paper = CGRect(x: corner.x, y: corner.y - size.height, width: size.width, height: size.height)
            XCTAssertTrue(screen.contains(paper))
            XCTAssertFalse(taken.contains { $0.intersects(paper) })
            taken.append(paper)
        }
        XCTAssertEqual(taken[0].maxX, 976)
    }

    func testASheetOfALostScreenComesBackOntoOne() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800), size = CGSize(width: 260, height: 300)
        XCTAssertEqual(Spread.kept(CGPoint(x: 2000, y: 500), size: size, on: [screen]), CGPoint(x: 740, y: 500))
        XCTAssertEqual(Spread.kept(CGPoint(x: 100, y: 500), size: size, on: [screen]), CGPoint(x: 100, y: 500))
    }

    func testASheetStaysWhollyOnTheScreenAndGoesToAnotherWithThePointer() {
        let left = CGRect(x: 0, y: 0, width: 1000, height: 800), right = CGRect(x: 1000, y: 100, width: 1200, height: 700), size = CGSize(width: 260, height: 300)
        func kept(_ x: CGFloat, _ y: CGFloat, by pointer: CGPoint? = nil) -> CGPoint { Spread.kept(CGPoint(x: x, y: y), size: size, on: [left, right], by: pointer) }
        XCTAssertEqual(kept(-90, 500), CGPoint(x: 0, y: 500))
        XCTAssertEqual(kept(300, 900), CGPoint(x: 300, y: 800))
        XCTAssertEqual(kept(300, 120), CGPoint(x: 300, y: 300))
        XCTAssertEqual(kept(900, 500, by: CGPoint(x: 990, y: 450)), CGPoint(x: 740, y: 500))
        XCTAssertEqual(kept(900, 500, by: CGPoint(x: 1010, y: 450)), CGPoint(x: 1000, y: 500))
        XCTAssertEqual(kept(300, 830, by: CGPoint(x: 400, y: 820)), CGPoint(x: 300, y: 800))
    }

    func testOnlyTheTickThatFinishesTheListSaysSo() {
        var sheet = sheet("Milk", "Bread")
        XCTAssertFalse(sheet.tick(sheet.todos[0].id))
        XCTAssertTrue(sheet.tick(sheet.todos[1].id))
        XCTAssertFalse(sheet.tick(sheet.todos[1].id))
    }

    func testALongListTakesANewColumnAndNoLineLiesPastTheHeight() {
        let places = Columns.places(of: Array(repeating: 24, count: 50), width: 200, gap: 20, tallest: 500)
        XCTAssertEqual(places.size, CGSize(width: 640, height: 480))
        XCTAssertEqual(places.corners[20], CGPoint(x: 220, y: 0))
        XCTAssertEqual(Columns.places(of: [24, 24], width: 200, gap: 20, tallest: 500).size, CGSize(width: 200, height: 48))
    }

    func testASheetThatGrowsPastTheFootOrTheSideOfItsScreenMovesBackOntoIt() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800), old = CGRect(x: 700, y: 50, width: 260, height: 200)
        XCTAssertEqual(Spread.grown(CGRect(x: 700, y: -50, width: 260, height: 300), from: old, in: screen).minY, 0)
        XCTAssertEqual(Spread.grown(CGRect(x: 700, y: 50, width: 520, height: 200), from: old, in: screen).maxX, 1000)
        XCTAssertEqual(Spread.grown(old.offsetBy(dx: 0, dy: -80), from: old, in: screen).minY, -30)
    }

    func testSheetsKeptByTheFirstVersionStillRead() throws {
        let kept = #"{"notes":[{"id":"7F793C09-09F2-46B7-BB70-59A628B6894A","title":"","made":803000000,"place":[1440,1060],"lines":[{"id":"E0ED305A-BD5E-4E28-9A7D-AF1A48277494","text":"Milk","done":true}]}]}"#
        let sheet = try XCTUnwrap(JSONDecoder().decode(Sheets.self, from: Data(kept.utf8)).all.first)
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk"])
        XCTAssertEqual(sheet.place, CGPoint(x: 1440, y: 1060))
        XCTAssertEqual(try JSONSerialization.jsonObject(with: JSONEncoder().encode(Sheets(all: [sheet]))) as? NSDictionary, try JSONSerialization.jsonObject(with: Data(kept.utf8)) as? NSDictionary)
    }

    /// A field measures its words narrower than it draws them, so words that just fit once took the height of two lines.
    @MainActor func testAnItemIsAsTallAsItsWordsOnEachLook() {
        for look in Look.allCases {
            for length in 20...60 {
                let words = String("Think about job and money strategy, then call the bank again".prefix(length))
                XCTAssertEqual(height(of: words, done: false, on: look), height(of: words, done: true, on: look), "\(look.rawValue): \(words)")
            }
        }
    }

    @MainActor private func height(of words: String, done: Bool, on look: Look) -> CGFloat {
        let blank = Array(repeating: Todo(text: "Milk"), count: 12).map { Todo(text: $0.text) }
        let state = SheetState(sheet: Sheet(made: Date(timeIntervalSince1970: 1_798_000_000), todos: [Todo(text: words, done: done)] + blank + [Todo()]), look: look)
        return NSHostingView(rootView: SheetView(state: state)).fittingSize.height
    }

    @MainActor func testAPageOfACalendarTakesNoNameAndTheOtherLooksDo() {
        for look in Look.allCases {
            let state = SheetState(sheet: sheet("Milk"), look: look)
            state.focus = .todo(state.sheet.todos[0].id)
            XCTAssertEqual(state.step(-1), look != .calendar, look.rawValue)
        }
    }

    /// The Mac gives a window that comes up its first field to write in, which would pale the date.
    @MainActor func testASheetLaidOnTheDesktopHoldsNoCaretUntilThePersonWrites() throws {
        let file = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent("\(UUID().uuidString)/sheets.json")
        try Sheets(all: [sheet("Milk")]).save(to: file)
        let desk = Desk(file: file)
        desk.lay()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.6))
        let window = try XCTUnwrap(desk.windows.first)
        XCTAssertNil(window.state.focus)
        XCTAssertFalse(window.firstResponder is NSTextView)
        window.close()
    }

    @MainActor func testABlankLineShowsOnlyOnAnEmptySheetOrWhileThePersonWritesInIt() {
        let empty = SheetState(sheet: sheet(), look: .macos)
        XCTAssertEqual(empty.shown.count, 1)

        let state = SheetState(sheet: sheet("Milk"), look: .macos)
        XCTAssertEqual(state.shown.map(\.text), ["Milk"])
        state.enter(after: state.sheet.todos[0].id)
        XCTAssertEqual(state.shown.map(\.text), ["Milk", ""])
        state.write("Bread", in: state.sheet.todos[1].id)
        XCTAssertEqual(state.shown.map(\.text), ["Milk", "Bread"])
        XCTAssertFalse(state.step(1))
        state.focus = nil
        XCTAssertEqual(state.shown.map(\.text), ["Milk", "Bread"])
    }

    /// Types in the running window, since a field can show letters that its sheet has refused.
    @MainActor func testANameStopsAtItsLongestInTheFieldToo() throws {
        let window = SheetWindow(state: SheetState(sheet: sheet("Milk"), look: .macos))
        window.orderFrontRegardless()
        window.write()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        window.state.focus = .title
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        let field = try XCTUnwrap(window.firstResponder as? NSTextView)
        for letter in "My very long name of a list that never ends" {
            field.insertText(String(letter), replacementRange: NSRange(location: NSNotFound, length: 0))
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        XCTAssertEqual(window.state.sheet.title, "My very long name of a l")
        XCTAssertEqual(field.string, window.state.sheet.title)
        window.close()
    }

    /// A field selects its words when a key ends it or moves to it, which shows as a flash.
    @MainActor func testNoKeySelectsTheWordsOfALine() throws {
        var kept = sheet("Milk", "Bread")
        kept.tick(kept.todos[1].id)
        let window = SheetWindow(state: SheetState(sheet: kept, look: .calendar))
        window.orderFrontRegardless()
        window.write()
        var isWatching = false, selected: [String] = []
        let watch = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 0) { _, _ in
            MainActor.assumeIsolated {
                if isWatching, let text = window.firstResponder as? NSTextView, text.selectedRange().length > 0 { selected.append(text.string) }
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), watch, .commonModes)
        defer { CFRunLoopRemoveObserver(CFRunLoopGetMain(), watch, .commonModes) }
        func wait() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3)) }
        func press(_ code: UInt16, _ letter: String) throws {
            window.sendEvent(try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: letter, charactersIgnoringModifiers: letter, isARepeat: false, keyCode: code)))
            wait()
        }
        wait()
        window.state.focus = .todo(kept.todos[1].id)
        wait()
        isWatching = true
        XCTAssertEqual((window.firstResponder as? NSTextView)?.string, "Bread", "a done line takes the caret")
        try press(36, "\r")
        XCTAssertEqual(window.state.focus, .todo(try XCTUnwrap(window.state.sheet.todos.last).id))
        try press(126, "\u{F700}")
        XCTAssertEqual(window.state.focus, .todo(kept.todos[1].id))
        try press(126, "\u{F700}")
        XCTAssertEqual(window.state.focus, .todo(kept.todos[0].id))
        XCTAssertEqual(selected, [])
        window.close()
    }

    /// A key as the Mac sends it, and time for the sheet to answer it.
    @MainActor private func press(_ code: UInt16, _ letter: String, in window: SheetWindow) throws {
        window.sendEvent(try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: letter, charactersIgnoringModifiers: letter, isARepeat: false, keyCode: code)))
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    }

    /// A click at a point from the top left corner of the paper.
    @MainActor private func click(_ x: CGFloat, _ y: CGFloat, in window: SheetWindow) throws {
        let at = CGPoint(x: SheetView.margin + x, y: window.frame.height - SheetView.margin - y)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)))
        }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    }

    @MainActor private func written(_ sheet: Sheet, _ look: Look, in line: Int) -> SheetWindow {
        let window = SheetWindow(state: SheetState(sheet: sheet, look: look))
        window.orderFrontRegardless()
        window.write()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
        window.state.focus = .todo(sheet.todos[line].id)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        return window
    }

    @MainActor func testReturnOnTheLastItemAddsABlankOneThatTakesTheNextLetter() throws {
        for look in Look.allCases {
            let window = written(sheet("Milk", "Bread"), look, in: 1)
            for (letter, count) in [("a", 3), ("b", 4)] {
                try press(36, "\r", in: window)
                XCTAssertEqual(window.state.shown.last?.text, "", "\(look)")
                XCTAssertEqual(window.state.focus, .todo(try XCTUnwrap(window.state.sheet.todos.last).id), "\(look)")
                try press(0, letter, in: window)
                XCTAssertEqual(window.state.sheet.written.count, count, "\(look)")
                XCTAssertEqual(window.state.sheet.written.last?.text, letter, "\(look)")
            }
            XCTAssertEqual(window.state.sheet.title, "", "\(look)")
            window.close()
        }
    }

    @MainActor func testErasingAnItemPutsTheCaretAtTheEndOfTheOneBefore() throws {
        for look in Look.allCases {
            for line in [1, 2] {
                let window = written(sheet("Milk", "a", "b"), look, in: line), before = window.state.sheet.todos[line - 1]
                try press(51, "\u{7f}", in: window)
                try press(51, "\u{7f}", in: window)
                XCTAssertEqual(window.state.focus, .todo(before.id), "\(look)")
                let text = try XCTUnwrap(window.firstResponder as? NSTextView, "\(look)")
                XCTAssertEqual(text.string, before.text, "\(look)")
                XCTAssertEqual(text.selectedRange().location, before.text.count, "\(look)")
                window.close()
            }
        }
    }

    /// SwiftUI loses the caret at times when lines come and go under it.
    @MainActor func testACaretThatIsLostOrAstrayGoesBackToItsLine() {
        let state = SheetState(sheet: sheet("Milk"), look: .sticker), line = SheetState.Focus.todo(state.sheet.todos[0].id)
        state.focus = line
        XCTAssertTrue(state.hear(.title), "it went astray on its way")
        XCTAssertFalse(state.hear(line))
        XCTAssertTrue(state.hear(nil), "it was lost")
        XCTAssertEqual(state.focus, line)
        XCTAssertFalse(state.hear(line))
        XCTAssertFalse(state.hear(.title), "the person clicked the name")
        XCTAssertEqual(state.focus, .title)
    }

    @MainActor func testReturnWithNoCaretWritesAtTheEnd() {
        let state = SheetState(sheet: sheet("Milk"), look: .sticker)
        state.enter()
        XCTAssertEqual(state.focus, .todo(state.sheet.todos[1].id))
    }

    @MainActor func testSheetsInFrontStayThereWhenOneIsDeletedUntilThePersonTurnsElsewhere() throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("sheets.json")
        try Sheets(all: [Sheet(made: Date()), Sheet(made: Date()), Sheet(made: Date())]).save(to: file)
        func wait() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.4)) }
        let desk = Desk(file: file)
        defer { desk.windows.forEach { $0.close() } }
        desk.lay()
        desk.open()
        wait()
        let deleted = desk.windows[2]
        XCTAssertTrue(deleted.isKeyWindow)

        desk.delete(deleted)
        wait()

        XCTAssertEqual(desk.windows.map(\.level), [.floating, .floating])
        XCTAssertEqual(desk.windows.filter(\.isKeyWindow).count, 1)
        XCTAssertEqual(desk.windows.compactMap(\.state.focus), [], "no sheet takes the caret by itself")

        let elsewhere = NSPanel(contentRect: CGRect(x: -3000, y: 0, width: 50, height: 50), styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
        elsewhere.isReleasedWhenClosed = false
        defer { elsewhere.close() }
        elsewhere.makeKeyAndOrderFront(nil)
        wait()
        XCTAssertEqual(desk.windows.map(\.level), [SheetWindow.desktop, SheetWindow.desktop])
    }

    func testASheetKeepsItsOwnLookAndColorAndOneFromBeforeHasNone() throws {
        var own = sheet("Milk")
        (own.look, own.color) = (.sticker, .pink)
        let kept = try JSONDecoder().decode(Sheet.self, from: JSONEncoder().encode(own))
        XCTAssertEqual(kept, own)
        let before = try JSONDecoder().decode(Sheet.self, from: JSONEncoder().encode(sheet("Milk")))
        XCTAssertNil(before.look)
        XCTAssertNil(before.color)
    }

    @MainActor func testSettingsChangeOnlyTheSheetsWithNoLookOfTheirOwn() throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("sheets.json")
        try Sheets(all: [sheet("Milk"), sheet("Bread")]).save(to: file)
        let desk = Desk(file: file)
        desk.wear(.openspot)
        desk.windows[0].state.wear(.calendar)
        desk.wear(.macos)
        XCTAssertEqual(desk.windows.map(\.state.look), [.calendar, .macos])
        XCTAssertNotNil(desk.windows[0].appearance, "paper stays light")
        desk.windows[0].state.wear(nil)
        XCTAssertEqual(desk.windows.map(\.state.look), [.macos, .macos])
        XCTAssertNil(desk.windows[0].appearance)
    }

    @MainActor func testKeysChangeTheLookOfTheSheetAndTheColorOfASticker() throws {
        let window = written(sheet("Milk"), .calendar, in: 0)
        func command(_ code: UInt16) throws -> Bool {
            let done = window.edits(try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code)))
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
            return done
        }
        for look in [Look.sticker, .openspot, .macos, .calendar, .sticker] {
            XCTAssertTrue(try command(37))
            XCTAssertEqual(window.state.look, look)
            XCTAssertEqual(try command(21), look == .sticker || look == .calendar, "\(look)")
            XCTAssertEqual(window.state.color, look == .sticker || look == .calendar ? .pink : nil)
            XCTAssertEqual(window.state.focus, .todo(window.state.sheet.todos[0].id), "the caret stays, \(look)")
        }
        window.close()
    }

    func testASheetKeepsItsColorAcrossTheLooksThatComeInIt() {
        XCTAssertEqual(Look.allCases.map { $0.color(for: .red) }, [.yellow, nil, nil, .red])
        XCTAssertEqual(Look.allCases.map { $0.color(for: nil) }, [.yellow, nil, nil, .red])
        for color in SheetColor.allCases {
            let keys = Set(Look.allCases.compactMap { $0.colors.dropFirst().firstIndex(of: color) })
            XCTAssertLessThanOrEqual(keys.count, 1, "\(color) has one key in each look")
        }
    }

    @MainActor func testASheetInANewLookTakesItsSizeAndStaysOnTheScreen() throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("sheets.json"), room = try XCTUnwrap(NSScreen.main).visibleFrame
        var low = sheet("Milk")
        low.place = CGPoint(x: room.maxX - 100, y: room.minY + 100)
        try Sheets(all: [low]).save(to: file)
        let desk = Desk(file: file), window = desk.windows[0]
        defer { window.close() }
        desk.lay()
        for look in Look.allCases + [.openspot] {
            window.state.wear(look)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
            XCTAssertEqual(window.paper.width, look.style(dark: false).width, accuracy: 0.5, "\(look)")
            XCTAssertTrue(room.insetBy(dx: -0.5, dy: -0.5).contains(window.paper), "\(look) \(window.paper) in \(room)")
        }
    }

    @MainActor func testAClickOnABoxTicksItAndTakesTheCaretAway() throws {
        for look in Look.allCases {
            let window = written(sheet("Milk", "Bread"), look, in: 1)
            let row = try XCTUnwrap(firstBox(in: window), "\(look)")
            for isDone in [true, false] {
                window.state.focus = .todo(window.state.sheet.todos[1].id)
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
                try click(row.x, row.y, in: window)
                XCTAssertEqual(window.state.sheet.todos[0].done, isDone, "\(look)")
                XCTAssertNil(window.state.focus, "\(look)")
                XCTAssertFalse(window.firstResponder is NSTextView, "\(look)")
            }
            window.close()
        }
    }

    @MainActor func testTheRedButtonOfAWindowDeletesItAndItsGreyOnesDoNothing() throws {
        let window = written(sheet("Milk"), .macos, in: 0)
        var acts: [SheetAct] = []
        window.state.tell = { acts.append($0) }
        for (x, act) in [(19, SheetAct.delete), (39, nil), (59, nil), (window.paper.width - 19, .add)] as [(CGFloat, SheetAct?)] {
            acts = []
            try click(x, 19, in: window)
            XCTAssertEqual(acts.filter { $0 == .delete || $0 == .add }, act.map { [$0] } ?? [], "at \(x)")
        }
        window.close()
    }

    /// From near the edge of the paper to just before the words, and as high as the line.
    @MainActor func testABoxAnswersAClickInAllTheRoomBesideItsWords() throws {
        for look in Look.allCases {
            let window = written(sheet("Milk", "Bread"), look, in: 1)
            let style = look.style(dark: false), box = try XCTUnwrap(firstBox(in: window), "\(look)")
            let left = style.insets.leading
            for (x, y) in [(left - 14, box.y), (left + 20, box.y), (left - 14, box.y - style.row / 2 + 2), (left + 20, box.y + style.row / 2 - 3)] {
                let was = window.state.sheet.todos[0].done
                try click(x, y, in: window)
                XCTAssertNotEqual(window.state.sheet.todos[0].done, was, "\(look) at \(x - left), \(y - box.y)")
            }
            window.close()
        }
    }

    /// The middle of the first line at its box, found by the field beside it.
    @MainActor private func firstBox(in window: SheetWindow) -> CGPoint? {
        func fields(_ view: NSView) -> [NSTextField] { ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap(fields) }
        guard let content = window.contentView, let field = fields(content).first(where: { $0.stringValue == "Milk" }) else { return nil }
        let middle = field.convert(CGPoint(x: field.bounds.midX, y: field.bounds.midY), to: nil)
        return CGPoint(x: window.state.look.style(dark: false).insets.leading + 7, y: window.frame.height - SheetView.margin - middle.y)
    }
}
