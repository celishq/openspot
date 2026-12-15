import AppKit
import OpenspotCore
import SwiftUI

final class HubTileBoard: NSView {
    private let model: SpotsModel
    private let shelf: HubTileShelf
    private lazy var pictures = TilePictures(model: model, shelf: shelf, board: self) { [weak self] in self?.showCard(of: $0) }
    private var palette: SpotPalette?
    private var band = HubTileBand()
    private var cells: [String: HubTileCell] = [:]
    private var spare: [HubTileCell] = []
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

    func take(chosen: Set<String>, lifted: String?, palette nextPalette: SpotPalette, goes nextGoes: Int, start: HubListStart) {
        if nextGoes != goes {
            goes = nextGoes
            goal = start
            DispatchQueue.main.async { [weak self] in self?.pictures.rest.settle() }
        }
        pictures.take(chosen: chosen, lifted: lifted)
        if nextPalette !== palette {
            palette = nextPalette
            redraw()
        }
        needsLayout = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        guard window != nil, let clip = enclosingScrollView?.contentView else { return pictures.end() }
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

    @objc private func scrolled(_ note: Notification) {
        pictures.rest.stir()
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
            pictures.freshen(band.ids)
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
        pictures.prepare()
    }

    private func show(_ id: String) {
        guard let frame = shelf.grid.frame(of: id), let drawing = pictures.drawing(of: id, sparing: band.ids) else { return }
        let cell = cells[id] ?? spare.popLast() ?? makeCell()
        cells[id] = cell
        if cell.isHidden { cell.isHidden = false }
        cell.show(drawing, at: frame)
        showCard(of: id)
    }

    private func showCard(of id: String) {
        cells[id]?.show(pictures.card(of: id), stage: shelf.stage)
    }

    private func redraw() {
        pictures.empty()
        for id in band.ids { show(id) }
        pictures.freshen(band.ids)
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
