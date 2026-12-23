import AppKit

/// The sheets on the desktop: one window for each, and the file that keeps them.
@MainActor
final class Desk {
    private let file: URL
    private var look = Look.sticker
    private(set) var windows: [SheetWindow] = []
    private var isLaid = false
    private var thrown: Sheet?
    private var saving: DispatchWorkItem?
    private var watch: NSObjectProtocol?

    init(file: URL) {
        self.file = file
        let sheets = Sheets.read(file)
        windows = sheets.all.map(window(of:))
        watch = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.keepOnScreen() }
        }
    }

    var sheets: Sheets { Sheets(all: windows.map(\.state.sheet)) }

    /// Dresses every sheet in the look of Settings, but the ones with a look of their own.
    func wear(_ look: Look) {
        guard look != self.look else { return }
        self.look = look
        for window in windows {
            window.state.common = look
            if window.state.sheet.look == nil { window.dress() }
        }
    }

    /// Shows the kept sheets on the desktop, without taking the keys from the front app.
    func lay() {
        guard !isLaid else { return }
        isLaid = true
        for window in windows { show(window) }
    }

    /// Brings each sheet in front, with one for today, and lets the person write in it.
    func open(now: Date = Date()) {
        if !sheets.holdsSheet(of: now) { return add(now: now) }
        for window in windows {
            window.level = .floating
            window.orderFrontRegardless()
        }
        if let today = windows.last(where: { Calendar.current.isDate($0.state.sheet.made, inSameDayAs: now) }) { write(in: today) }
    }

    /// Makes a sheet for today.
    func add(now: Date = Date()) {
        let window = window(of: Sheet(made: now))
        windows.append(window)
        show(window)
        write(in: window)
        changed()
    }

    /// Takes a sheet off the desktop, and offers it back when it held something.
    func throwAway(_ window: SheetWindow) {
        guard let index = windows.firstIndex(of: window) else { return }
        windows.remove(at: index)
        if window.isKeyWindow { handOn() }
        NSAnimationContext.runAnimationGroup { change in
            change.duration = 0.2
            window.animator().alphaValue = 0
        } completionHandler: { MainActor.assumeIsolated { window.close() } }
        changed()
        let sheet = window.state.sheet
        guard !sheet.isEmpty else { return }
        thrown = sheet
        let name = sheet.title.isEmpty ? sheet.date() : sheet.title
        DispatchQueue.global().async {
            _ = openspot(["notify", "--id", "thrown", "--action", "restore", "--timeout", "10s", "--detail", "Click to bring it back.", "--title", "Threw away \(name)"])
        }
    }

    /// Gives the keys to the next sheet in front. With none of them key, they would all sink to the desktop, though the
    /// person is still among them.
    private func handOn() {
        guard let next = windows.filter({ $0.level == .floating }).min(by: { $0.orderedIndex < $1.orderedIndex }) else { return }
        next.write()
        next.makeFirstResponder(nil)
    }

    /// Puts the last sheet thrown away back where it was.
    func restore() {
        guard let sheet = thrown else { return }
        thrown = nil
        let window = window(of: sheet)
        windows.append(window)
        show(window)
        window.write()
        changed()
    }

    func save() {
        saving?.cancel()
        saving = nil
        do {
            try sheets.save(to: file)
        } catch {
            FileHandle.standardError.write(Data("To-Do List cannot save your sheets: \(error.localizedDescription)\n".utf8))
        }
    }

    private func window(of sheet: Sheet) -> SheetWindow {
        let state = SheetState(sheet: sheet, look: look)
        let window = SheetWindow(state: state)
        state.tell = { [weak self, weak window] act in
            guard let self, let window else { return }
            answer(act, of: window)
        }
        return window
    }

    private func answer(_ act: SheetAct, of window: SheetWindow) {
        switch act {
        case .changed: changed()
        case .finished: if let screen = window.screen { Confetti.burst(of: window.state.style(dark: false).confetti, from: window.paper, on: screen) }
        case .moved:
            keepOnScreen(window)
            fit(window)
            sink()
        case .dressed: window.dress()
        case .left: sink()
        case .add: add()
        case .throwAway: throwAway(window)
        }
    }

    private var screens: [CGRect] { NSScreen.screens.map(\.visibleFrame) }

    private func show(_ window: SheetWindow) {
        let size = window.paper.size
        let taken = windows.filter { $0 !== window && $0.isPlaced }.map(\.paper)
        let screen = NSScreen.main?.visibleFrame ?? screens.first ?? .zero
        let corner = window.state.sheet.place.map { Spread.kept($0, size: size, on: screens) } ?? Spread.place(for: size, on: screen, beside: taken)
        window.put(at: corner)
        fit(window)
        window.isPlaced = true
        window.keepPlace()
        window.orderFrontRegardless()
        // The Mac puts the caret in the first field of a window that comes up.
        window.makeFirstResponder(nil)
    }

    /// Lets a sheet grow as tall as the screen it lies on.
    private func fit(_ window: SheetWindow) {
        guard let room = window.screen?.visibleFrame else { return }
        window.state.tallest = room.height - 16
    }

    private func write(in window: SheetWindow) {
        window.write()
        DispatchQueue.main.async { window.state.writeAtEnd() }
    }

    /// Sends every sheet back to the desktop, unless the person moved from one sheet to another.
    private func sink() {
        DispatchQueue.main.async { [self] in
            guard !windows.contains(where: \.isKeyWindow) else { return }
            windows.forEach { $0.level = SheetWindow.desktop }
        }
    }

    private func keepOnScreen() {
        windows.forEach(keepOnScreen)
    }

    private func keepOnScreen(_ window: SheetWindow) {
        window.put(at: Spread.kept(window.corner, size: window.paper.size, on: screens))
        window.keepPlace()
    }

    /// Saves half a second after the last change.
    private func changed() {
        saving?.cancel()
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.save() } }
        saving = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }
}
