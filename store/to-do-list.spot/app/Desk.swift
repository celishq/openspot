import AppKit

/// The sheets on the desktop: one window for each, and the file that keeps them.
@MainActor
final class Desk {
    private let file: URL
    private var look = Look.sticker
    private(set) var panels: [SheetPanel] = []
    private var isLaid = false
    private var thrown: Note?
    private var saving: DispatchWorkItem?
    private var watch: NSObjectProtocol?

    init(file: URL) {
        self.file = file
        let pile = Pile.read(file)
        panels = pile.notes.map(panel(of:))
        watch = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.keepOnScreen() }
        }
    }

    var pile: Pile { Pile(notes: panels.map(\.page.note)) }

    /// Dresses every sheet in the look of Settings.
    func wear(_ look: Look) {
        guard look != self.look else { return }
        self.look = look
        for panel in panels {
            panel.page.look = look
            panel.dress()
        }
    }

    /// Shows the kept sheets on the desktop, without taking the keys from the front app.
    func lay() {
        guard !isLaid else { return }
        isLaid = true
        for panel in panels { show(panel) }
    }

    /// Brings each sheet in front, with one for today, and lets the person write in it.
    func open(now: Date = Date()) {
        if !pile.holdsSheet(of: now) { return add(now: now) }
        for panel in panels {
            panel.level = .floating
            panel.orderFrontRegardless()
        }
        if let today = panels.last(where: { Calendar.current.isDate($0.page.note.made, inSameDayAs: now) }) { write(in: today) }
    }

    /// Makes a sheet for today.
    func add(now: Date = Date()) {
        let panel = panel(of: Note(made: now))
        panels.append(panel)
        show(panel)
        write(in: panel)
        changed()
    }

    /// Takes a sheet off the desktop, and offers it back when it held something.
    func throwAway(_ panel: SheetPanel) {
        guard let index = panels.firstIndex(of: panel) else { return }
        panels.remove(at: index)
        NSAnimationContext.runAnimationGroup { change in
            change.duration = 0.2
            panel.animator().alphaValue = 0
        } completionHandler: { MainActor.assumeIsolated { panel.close() } }
        changed()
        let note = panel.page.note
        guard !note.isEmpty else { return }
        thrown = note
        let name = note.title.isEmpty ? note.date() : note.title
        DispatchQueue.global().async {
            _ = openspot(["notify", "--id", "thrown", "--action", "restore", "--timeout", "10s", "--detail", "Click to bring it back.", "--title", "Threw away \(name)"])
        }
    }

    /// Puts the last sheet thrown away back where it was.
    func restore() {
        guard let note = thrown else { return }
        thrown = nil
        let panel = panel(of: note)
        panels.append(panel)
        show(panel)
        panel.write()
        changed()
    }

    func save() {
        saving?.cancel()
        saving = nil
        do {
            try pile.save(to: file)
        } catch {
            FileHandle.standardError.write(Data("To-Do List cannot save your sheets: \(error.localizedDescription)\n".utf8))
        }
    }

    private func panel(of note: Note) -> SheetPanel {
        let page = Page(note: note, look: look)
        let panel = SheetPanel(page: page)
        page.changed = { [weak self] in self?.changed() }
        panel.moved = { [weak self, weak panel] in
            guard let self, let panel else { return }
            keepOnScreen(panel)
            fit(panel)
            sink()
        }
        panel.left = { [weak self] in self?.sink() }
        page.add = { [weak self] in self?.add() }
        page.finished = { [weak panel] in
            guard let panel, let screen = panel.screen else { return }
            Confetti.burst(from: panel.paper, on: screen)
        }
        page.throwAway = { [weak self, weak panel] in
            guard let self, let panel else { return }
            throwAway(panel)
        }
        return panel
    }

    private var screens: [CGRect] {
        let all = NSScreen.screens
        return all.map(\.visibleFrame)
    }

    private func show(_ panel: SheetPanel) {
        let size = panel.paper.size
        let taken = panels.filter { $0 !== panel && $0.isPlaced }.map(\.paper)
        let screen = NSScreen.main?.visibleFrame ?? screens.first ?? .zero
        let corner = panel.page.note.place.map { Spread.kept($0, size: size, on: screens) } ?? Spread.place(for: size, on: screen, beside: taken)
        panel.put(at: corner)
        fit(panel)
        panel.isPlaced = true
        panel.keepPlace()
        panel.orderFrontRegardless()
    }

    /// Lets a sheet grow as tall as the screen it lies on.
    private func fit(_ panel: SheetPanel) {
        guard let room = panel.screen?.visibleFrame else { return }
        panel.page.tallest = room.height - 16
    }

    private func write(in panel: SheetPanel) {
        panel.write()
        DispatchQueue.main.async { panel.page.writeAtEnd() }
    }

    /// Sends every sheet back to the desktop, unless the person moved from one sheet to another.
    private func sink() {
        DispatchQueue.main.async { [self] in
            guard !panels.contains(where: \.isKeyWindow) else { return }
            panels.forEach { $0.level = SheetPanel.desktop }
        }
    }

    private func keepOnScreen() {
        panels.forEach(keepOnScreen)
    }

    private func keepOnScreen(_ panel: SheetPanel) {
        panel.put(at: Spread.kept(panel.corner, size: panel.paper.size, on: screens))
        panel.keepPlace()
    }

    /// Saves half a second after the last change.
    private func changed() {
        saving?.cancel()
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.save() } }
        saving = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }
}
