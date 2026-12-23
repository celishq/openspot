import AppKit

/// The sheets on the desktop: one window for each.
@MainActor
final class Desk {
    private let file: SheetsFile
    private var look = Look.sticker
    private(set) var windows: [SheetWindow] = []
    private var isLaid = false
    private var deleted: Sheet?
    private var watch: NSObjectProtocol?

    init(file: URL) {
        self.file = SheetsFile(file)
        windows = self.file.read().map(window(of:))
        watch = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.windows.forEach(self.keepOnScreen)
            }
        }
    }

    private var sheets: [Sheet] { windows.map(\.state.sheet) }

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
        guard let today = windows.last(where: { Calendar.current.isDate($0.state.sheet.made, inSameDayAs: now) }) else { return add(now: now) }
        for window in windows {
            window.level = .floating
            window.orderFrontRegardless()
        }
        write(in: today)
    }

    /// Makes a sheet for today.
    func add(now: Date = Date()) {
        write(in: add(Sheet(made: now)))
    }

    /// Lays one more sheet on the desktop.
    private func add(_ sheet: Sheet) -> SheetWindow {
        let window = window(of: sheet)
        windows.append(window)
        show(window)
        changed()
        return window
    }

    /// Takes a sheet off the desktop, and offers it back when it held something.
    func delete(_ window: SheetWindow) {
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
        deleted = sheet
        let name = sheet.title.isEmpty ? sheet.date() : sheet.title
        DispatchQueue.global().async {
            _ = openspot(["notify", "--id", "deleted", "--action", "restore", "--timeout", "10s", "--detail", "Click to bring it back.", "--title", "Deleted \(name)"])
        }
    }

    /// Gives the keys to the next sheet in front. With none of them key, they would all sink to the desktop, though the
    /// person is still among them.
    private func handOn() {
        guard let next = windows.filter({ $0.level == .floating }).min(by: { $0.orderedIndex < $1.orderedIndex }) else { return }
        next.write()
        next.makeFirstResponder(nil)
    }

    /// Puts the last deleted sheet back where it was.
    func restore() {
        guard let sheet = deleted else { return }
        deleted = nil
        add(sheet).write()
    }

    func save() { file.save(sheets) }
    private func changed() { file.saveSoon(sheets) }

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
        case .delete: delete(window)
        }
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
}
