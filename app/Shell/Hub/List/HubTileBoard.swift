import AppKit
import OpenspotCore
import SwiftUI

final class HubTileBoard: NSView {
    private static let pause = Duration.milliseconds(16)

    private let model: SpotsModel
    private let shelf: HubTileShelf
    private let studio = HubTileStudio()
    private var chosen: Set<String> = []
    private var lifted: String?
    private var palette: SpotPalette?
    private var band = HubTileBand()
    private var cells: [String: HubTileCell] = [:]
    private var spare: [HubTileCell] = []
    private var ahead: Task<Void, Never>?
    private var watch = 0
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

    func take(chosen nextChosen: Set<String>, lifted nextLifted: String?, palette nextPalette: SpotPalette, goes nextGoes: Int, start: HubListStart) {
        if nextGoes != goes {
            goes = nextGoes
            if case .row(let id) = start { goal = id } else { goal = nil }
        }
        if nextPalette !== palette {
            palette = nextPalette
            for cell in Array(cells.values) + spare { cell.redraw() }
            redrawCards()
        }
        if nextChosen != chosen || nextLifted != lifted {
            chosen = nextChosen
            lifted = nextLifted
            for (id, cell) in cells { cell.mark(look(of: id)) }
        }
        needsLayout = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        guard window != nil, let clip = enclosingScrollView?.contentView else { return rest() }
        clip.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: clip)
        needsLayout = true
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        redrawCards()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        redrawCards()
    }

    private func rest() {
        ahead?.cancel()
        ahead = nil
        watch += 1
        studio.end()
    }

    @objc private func scrolled(_ note: Notification) {
        step()
    }

    override func layout() {
        super.layout()
        model.hub.keep(grid: shelf.grid)
        step()
        for id in band.ids { show(id) }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            reachGoal()
            freshen()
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

    private func step() {
        let seen = visibleRect
        guard window != nil, seen.height > 0 else { return }
        guard let step = band.take(shelf.grid.tiles(in: seen.minY - SpotTokens.hubTile...seen.maxY + SpotTokens.hubTile)) else { return }
        for id in step.left {
            guard let cell = cells.removeValue(forKey: id) else { continue }
            cell.isHidden = true
            spare.append(cell)
        }
        for id in step.entered {
            show(id)
            freshen(id)
        }
        follow()
        prepare()
    }

    private func show(_ id: String) {
        guard let face = shelf.faces[id], let frame = shelf.grid.frame(of: id) else { return }
        let cell = cells[id] ?? spare.popLast() ?? makeCell()
        cells[id] = cell
        if cell.isHidden { cell.isHidden = false }
        cell.show(face, look: look(of: id), at: frame)
        cell.show(shelf.image(of: id), stage: shelf.stage)
    }

    private func look(of id: String) -> HubTileLook {
        HubTileLook(isPicked: chosen.contains(id), isLifted: lifted == id)
    }

    private func redrawCards() {
        studio.end()
        shelf.empty()
        for id in band.ids { freshen(id) }
        prepare()
    }

    private func freshen() {
        for id in band.ids { freshen(id) }
        follow()
        prepare()
    }

    private func freshen(_ id: String) {
        guard let face = shelf.faces[id], shelf.image(of: id)?.card != HubTileCard(face, in: model) else { return }
        shoot(id)
    }

    private func shoot(_ id: String) {
        guard let window, shelf.stage.width > 0, let face = shelf.faces[id] else { return }
        let card = HubTileCard(face, in: model)
        let size = shelf.stage
        studio.shoot(id, HubTileStage(model: model, card: card, size: size), size: size, beside: window) { [weak self] image in
            guard let self else { return }
            let image = HubTileImage(card: card, size: size, image: image)
            shelf.keep(image, of: id, near: near)
            cells[id]?.show(image, stage: shelf.stage)
        }
    }

    private func follow() {
        watch += 1
        let current = watch
        withObservationTracking {
            for id in band.ids { if let face = shelf.faces[id] { _ = HubTileCard(face, in: model) } }
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.watch == current else { return }
                self.freshen()
            }
        }
    }

    private var near: [String] {
        let seen = visibleRect
        return shelf.nearest(shelf.grid.tiles(in: seen.minY - seen.height...seen.maxY + seen.height), to: seen.midY, scale: window?.backingScaleFactor ?? 1)
    }

    private var due: String? {
        near.first { shelf.image(of: $0)?.size != shelf.stage }
    }

    private func prepare() {
        guard window != nil, ahead == nil, due != nil else { return }
        ahead = Task { [weak self] in
            while let self, let next = due {
                shoot(next)
                try? await Task.sleep(for: Self.pause)
                guard !Task.isCancelled else { return }
            }
            self?.ahead = nil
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
