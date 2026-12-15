import AppKit
import OpenspotCore
import SwiftUI

final class HubTileBoard: NSView {
    private let model: SpotsModel
    private let shelf: HubTileShelf
    private var chosen: Set<String> = []
    private var ink: SpotColor?
    private var fill: Double?
    private var cells: [String: HubTileCell] = [:]
    private var spare: [HubTileCell] = []
    private var ahead: Task<Void, Never>?
    private var goes: Int?
    private var goal: String?

    init(model: SpotsModel, shelf: HubTileShelf) {
        self.model = model
        self.shelf = shelf
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    func take(chosen nextChosen: Set<String>, ink nextInk: SpotColor, fill nextFill: Double, goes nextGoes: Int, start: HubListStart) {
        if nextGoes != goes {
            goes = nextGoes
            if case .row(let id) = start { goal = id } else { goal = nil }
        }
        if nextInk != ink || nextFill != fill {
            ink = nextInk
            fill = nextFill
            for cell in Array(cells.values) + spare { cell.redraw() }
        }
        if nextChosen != chosen {
            let changed = chosen.symmetricDifference(nextChosen)
            chosen = nextChosen
            for id in changed { cells[id]?.mark(isPicked: nextChosen.contains(id)) }
        }
        needsLayout = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        guard window != nil, let clip = enclosingScrollView?.contentView else {
            ahead?.cancel()
            ahead = nil
            return
        }
        clip.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: clip)
        needsLayout = true
    }

    @objc private func scrolled(_ note: Notification) {
        place()
    }

    override func layout() {
        super.layout()
        model.hub.keep(grid: shelf.grid)
        showCells()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            shelf.settle()
            reachGoal()
            place()
        }
    }

    private func reachGoal() {
        guard let goal, let frame = shelf.grid.frame(of: goal), let scroll = enclosingScrollView, let document = scroll.documentView else { return }
        self.goal = nil
        let clip = scroll.contentView
        let insets = scroll.contentInsets
        let last = max(-insets.top, document.frame.height + insets.bottom - clip.bounds.height)
        clip.scroll(to: CGPoint(x: clip.bounds.minX, y: min(max(convert(frame, to: document).midY - clip.bounds.height / 2, -insets.top), last)))
        scroll.reflectScrolledClipView(clip)
    }

    private var near: [String] {
        let seen = visibleRect
        return shelf.nearest(shelf.grid.tiles(in: seen.minY - seen.height...seen.maxY + seen.height), to: seen.midY)
    }

    private func place() {
        showCells()
        let seen = visibleRect
        guard window != nil, seen.height > 0 else { return }
        let inSight = shelf.grid.tiles(in: seen.minY...seen.maxY)
        shelf.stage(inSight, around: seen.midY)
        shelf.see(Set(inSight))
        guard ahead == nil, near.contains(where: { !shelf.hasStage($0) }) else { return }
        ahead = Task { [weak self] in await self?.prepare() }
    }

    private func prepare() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: HubTileShelf.aheadPause)
            guard !Task.isCancelled else { return }
            let middle = visibleRect.midY
            guard let next = near.filter({ !shelf.hasStage($0) }).min(by: { shelf.distance($0, from: middle) < shelf.distance($1, from: middle) }) else { break }
            shelf.stage([next], around: middle)
        }
        if !Task.isCancelled { ahead = nil }
    }

    private func showCells() {
        let seen = visibleRect
        guard window != nil, seen.height > 0 else { return }
        let shown = shelf.grid.tiles(in: seen.minY - SpotTokens.hubTile...seen.maxY + SpotTokens.hubTile)
        let kept = Set(shown)
        for (id, cell) in cells where !kept.contains(id) {
            cells[id] = nil
            cell.isHidden = true
            spare.append(cell)
        }
        for id in shown {
            guard let face = shelf.faces[id], let frame = shelf.grid.frame(of: id) else { continue }
            let cell = cells[id] ?? spare.popLast() ?? makeCell()
            cells[id] = cell
            if cell.isHidden { cell.isHidden = false }
            cell.show(face, isPicked: chosen.contains(id), at: frame)
        }
    }

    private func makeCell() -> HubTileCell {
        let cell = HubTileCell()
        cell.pick = { [model] in model.pick($0) }
        cell.get = { [model] in model.get($0) }
        addSubview(cell)
        return cell
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}
