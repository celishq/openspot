import AppKit
import OpenspotCore
import SwiftUI

final class HubTileBoard: NSView {
    private static let pause = Duration.milliseconds(16)
    private static let rest = Duration.milliseconds(100)

    private let model: SpotsModel
    private let shelf: HubTileShelf
    private lazy var studio = HubTileStudio { [weak self] in self?.isStill != false }
    private let sources = HubTileSources()
    private var chosen: Set<String> = []
    private var lifted: String?
    private var palette: SpotPalette?
    private var band = HubTileBand()
    private var cells: [String: HubTileCell] = [:]
    private var spare: [HubTileCell] = []
    private var ahead: Task<Void, Never>?
    private var watch = 0
    private var cards: [String: HubTileCard]?
    private var moved = -CFTimeInterval.infinity
    private var goes: Int?
    private var goal: HubListStart?
    private var press: HubTilePress?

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
            goal = start
            DispatchQueue.main.async { [weak self] in self?.moved = -.infinity }
        }
        if nextPalette !== palette {
            palette = nextPalette
            redraw()
        }
        if nextChosen != chosen || nextLifted != lifted {
            chosen = nextChosen
            lifted = nextLifted
        }
        cards = nil
        needsLayout = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        guard window != nil, let clip = enclosingScrollView?.contentView else { return rest() }
        model.hub.keep { [weak self] in self?.origin ?? .zero }
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: clip)
        needsLayout = true
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        needsLayout = true
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        redraw()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        redraw()
    }

    private var origin: CGPoint {
        guard let content = window?.contentView else { return .zero }
        let corner = convert(CGPoint.zero, to: content)
        return content.isFlipped ? corner : CGPoint(x: corner.x, y: content.bounds.height - corner.y)
    }

    private var isSeen: Bool {
        window != nil && visibleRect.height > 0
    }

    private var isStill: Bool {
        CACurrentMediaTime() - moved > MotionTokens.scrollRest
    }

    private func rest() {
        cards = nil
        ahead?.cancel()
        ahead = nil
        watch += 1
        studio.end()
        sources.follow([])
    }

    @objc private func scrolled(_ note: Notification) {
        moved = CACurrentMediaTime()
        if goal == nil, window != nil, let scroll = enclosingScrollView { model.hub.keep(listOffset: scroll.contentView.bounds.minY + scroll.contentInsets.top) }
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
        guard let goal, let scroll = enclosingScrollView, let page = scroll.documentView else { return }
        self.goal = nil
        let clip = scroll.contentView
        let top = -scroll.contentInsets.top
        let last = max(top, page.frame.height + scroll.contentInsets.bottom - clip.bounds.height)
        let place = switch goal {
        case .top: top
        case .offset(let offset): top + offset
        case .row(let id): shelf.grid.frame(of: id).map { convert($0, to: page).midY - clip.bounds.height / 2 } ?? clip.bounds.minY
        }
        clip.scroll(to: CGPoint(x: clip.bounds.minX, y: min(max(place, top), last)))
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
        for id in step.entered { show(id) }
        prepare()
    }

    private func show(_ id: String) {
        guard let frame = shelf.grid.frame(of: id), let print = print(of: id, size: frame.size, sparing: band.ids) else { return }
        let cell = cells[id] ?? spare.popLast() ?? makeCell()
        cells[id] = cell
        if cell.isHidden { cell.isHidden = false }
        cell.show(print, at: frame)
        cell.show(shelf.image(of: id), stage: shelf.stage)
    }

    private func look(of id: String) -> HubTileLook {
        HubTileLook(isPicked: chosen.contains(id), isLifted: lifted == id)
    }

    private func print(of id: String, size: CGSize, sparing near: [String]) -> HubFaceImage? {
        guard let window, let face = shelf.faces[id] else { return nil }
        let look = look(of: id)
        if let kept = shelf.print(of: id), kept.shows(face, size: size, look: look) { return kept }
        var image: CGImage?
        effectiveAppearance.performAsCurrentDrawingAppearance {
            image = LayerPicture(size: size, in: window).image { HubTilePrint(face: face, size: size, look: look).draw() }
        }
        guard let image else { return nil }
        let print = HubFaceImage(face: face, size: size, look: look, image: image)
        shelf.keep(print, near: near)
        return print
    }

    private func redraw() {
        studio.end()
        shelf.empty()
        for id in band.ids { show(id) }
        freshen()
    }

    private func freshen() {
        guard window != nil else { return }
        if shelf.hasNoCard { for id in band.ids { shoot(id) } }
        prepare()
    }

    private func card(of id: String) -> HubTileCard? {
        shelf.faces[id].map { HubTileCard($0, in: model, sources: sources) }
    }

    @discardableResult
    private func shoot(_ id: String) -> Bool {
        guard let window, shelf.stage.width > 0, let card = card(of: id) else { return false }
        let size = shelf.stage
        let stage = HubTileStage(model: model, card: card, size: size)
        return studio.shoot(id, stage, size: size, beside: window, waits: shelf.image(of: id) != nil) { [weak self] image, isWhole in
            guard let self else { return }
            let image = HubTileImage(card: card, size: size, isWhole: isWhole, image: image)
            shelf.keep(image, of: id, near: near)
            cells[id]?.show(image, stage: shelf.stage)
            prepare()
        }
    }

    private func follow() -> [String: HubTileCard] {
        if let cards { return cards }
        watch += 1
        let current = watch
        let next = withObservationTracking {
            shelf.faces.mapValues { HubTileCard($0, in: model, sources: sources) }
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.watch == current else { return }
                self.cards = nil
                self.prepare()
            }
        }
        cards = next
        return next
    }

    private var near: [String] {
        shelf.nearest(to: visibleRect.midY, scale: window?.backingScaleFactor ?? 1)
    }

    private func isDue(_ id: String, _ cards: [String: HubTileCard]) -> Bool {
        guard !studio.isShooting(id) else { return false }
        guard let image = shelf.image(of: id) else { return true }
        return !image.isWhole || image.size != shelf.stage || image.card != cards[id]
    }

    private func draw(_ id: String, _ cards: [String: HubTileCard]) -> Bool {
        if isDue(id, cards) { return shoot(id) }
        return shelf.grid.frame(of: id).flatMap { print(of: id, size: $0.size, sparing: near) } != nil
    }

    private func lacksPrint(_ id: String) -> Bool {
        guard let face = shelf.faces[id], let size = shelf.grid.frame(of: id)?.size else { return false }
        return shelf.print(of: id)?.shows(face, size: size, look: look(of: id)) != true
    }

    private func prepare() {
        guard isSeen, ahead == nil else { return }
        ahead = Task { [weak self] in
            var tried: Set<String> = []
            var isDrawn = false
            while !Task.isCancelled, let self, isSeen {
                guard isStill else {
                    try? await Task.sleep(for: Self.rest)
                    guard !Task.isCancelled else { return }
                    continue
                }
                let cards = follow()
                let near = near
                sources.follow(near.reduce(into: []) { $0.formUnion(cards[$1]?.pictures ?? []) })
                if let next = near.first(where: { !tried.contains($0) && (isDue($0, cards) || lacksPrint($0)) }) {
                    tried.insert(next)
                    if draw(next, cards) { isDrawn = true }
                    try? await Task.sleep(for: Self.pause)
                    guard !Task.isCancelled else { return }
                } else if isDrawn {
                    tried = []
                    isDrawn = false
                } else {
                    break
                }
            }
            guard !Task.isCancelled else { return }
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
        !isHidden && frame.contains(point) ? self : nil
    }

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    override func mouseDown(with event: NSEvent) {
        press = HubTilePress(start: place(of: event))
    }

    override func mouseDragged(with event: NSEvent) {
        let point = place(of: event)
        guard var press, press.moves(to: point) else { return }
        if press.dragged == nil { press.dragged = model.hubCard(atWindow: press.start) }
        self.press = press
        guard let dragged = press.dragged else { return }
        withTransaction(HubItemDrag.still) { model.dragItem(dragged, to: model.hub.panelPoint(of: point), from: model.hub.panelPoint(of: press.start)) }
    }

    override func mouseUp(with event: NSEvent) {
        let point = place(of: event)
        guard let press else { return }
        self.press = nil
        if press.dragged != nil { return model.dropItem(at: model.hub.panelPoint(of: point)) }
        if !press.hasMoved, let id = model.hubRow(atWindow: point) { pick(id, at: point, flags: event.modifierFlags) }
    }

    private func place(of event: NSEvent) -> CGPoint {
        let point = convert(event.locationInWindow, from: nil)
        return CGPoint(x: origin.x + point.x, y: origin.y + point.y)
    }

    private func pick(_ id: String, at point: CGPoint, flags: NSEvent.ModifierFlags) {
        if let face = shelf.faces[id], let frame = model.hub.frame(inWindowOf: id),
           HubTilePrint(face: face, size: frame.size, look: HubTileLook()).getArea?.offsetBy(dx: frame.minX, dy: frame.minY).contains(point) == true {
            return model.get(id)
        }
        if flags.contains(.command) {
            model.togglePick(id)
        } else if flags.contains(.shift) {
            model.extendPick(to: id)
        } else {
            model.pick(id)
        }
    }
}
