import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class TilePictures {
    private static let cardBytes = 16 << 20
    private static let drawingBytes = 24 << 20
    private static let pause = Duration.milliseconds(16)

    let rest = ScrollRest()
    private let model: SpotsModel
    private let shelf: HubTileShelf
    private weak var board: NSView?
    private let changed: (String) -> Void
    private lazy var studio = HubTileStudio(rest: rest)
    private let sources = HubTileSources()
    private var cards = HubTilePrints<TilePicture<HubTileCard>>(limit: cardBytes, bytes: \.bytes)
    private var drawings = HubTilePrints<TilePicture<HubTilePrint>>(limit: drawingBytes, bytes: \.bytes)
    private var chosen: Set<String> = []
    private var lifted: String?
    private var due: [String: HubTileCard]?
    private var watch = 0
    private var ahead: Task<Void, Never>?

    init(model: SpotsModel, shelf: HubTileShelf, board: NSView, changed: @escaping (String) -> Void) {
        self.model = model
        self.shelf = shelf
        self.board = board
        self.changed = changed
    }

    func take(chosen: Set<String>, lifted: String?) {
        self.chosen = chosen
        self.lifted = lifted
        due = nil
    }

    func card(of id: String) -> TilePicture<HubTileCard>? {
        cards[id]
    }

    func drawing(of id: String, sparing near: [String]) -> TilePicture<HubTilePrint>? {
        guard let board, let window = board.window, let drawing = drawing(of: id) else { return nil }
        if let kept = drawings[id], kept.shows(drawing, size: drawing.size) { return kept }
        var image: CGImage?
        board.effectiveAppearance.performAsCurrentDrawingAppearance {
            image = LayerPicture(size: drawing.size, in: window).image { drawing.draw() }
        }
        guard let image else { return nil }
        let picture = TilePicture(subject: drawing, size: drawing.size, image: image)
        drawings.keep(picture, of: id, sparing: near)
        return picture
    }

    func empty() {
        studio.end()
        cards.empty()
        drawings.empty()
    }

    func freshen(_ shown: [String]) {
        guard board?.window != nil else { return }
        if cards.isEmpty { for id in shown { shoot(id) } }
        prepare()
    }

    func end() {
        due = nil
        ahead?.cancel()
        ahead = nil
        watch += 1
        studio.end()
        sources.follow([])
    }

    func prepare() {
        guard isSeen, ahead == nil else { return }
        ahead = Task { [weak self] in
            var tried: Set<String> = []
            var isDrawn = false
            while !Task.isCancelled, let self, isSeen {
                guard rest.isStill else {
                    await rest.still()
                    continue
                }
                let due = follow()
                let near = near
                sources.follow(near.reduce(into: []) { $0.formUnion(due[$1]?.pictures ?? []) })
                if let next = near.first(where: { !tried.contains($0) && (lacksCard($0, due) || lacksDrawing($0)) }) {
                    tried.insert(next)
                    if lacksCard(next, due) ? shoot(next) : drawing(of: next, sparing: near) != nil { isDrawn = true }
                    try? await Task.sleep(for: Self.pause)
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

    private var isSeen: Bool {
        board.map { $0.window != nil && $0.visibleRect.height > 0 } ?? false
    }

    private var near: [String] {
        guard let board, let first = shelf.faces.keys.first, let size = shelf.grid.frame(of: first)?.size else { return [] }
        let scale = board.window?.backingScaleFactor ?? 1
        let card = Int(size.width * scale * shelf.stage.height * scale) * 4
        guard card > 0 else { return [] }
        let count = min(Self.cardBytes / card, Self.drawingBytes / (Int(size.width * scale * size.height * scale) * 4))
        return shelf.nearest(to: board.visibleRect.midY, count: count)
    }

    private func drawing(of id: String) -> HubTilePrint? {
        guard let face = shelf.faces[id], let size = shelf.grid.frame(of: id)?.size else { return nil }
        return HubTilePrint(face: face, size: size, look: HubTileLook(isPicked: chosen.contains(id), isLifted: lifted == id))
    }

    private func lacksDrawing(_ id: String) -> Bool {
        guard let drawing = drawing(of: id) else { return false }
        return drawings[id]?.shows(drawing, size: drawing.size) != true
    }

    private func lacksCard(_ id: String, _ due: [String: HubTileCard]) -> Bool {
        !studio.isShooting(id) && cards[id]?.shows(due[id], size: shelf.stage) != true
    }

    @discardableResult
    private func shoot(_ id: String) -> Bool {
        let size = shelf.stage
        guard let window = board?.window, size.width > 0, let face = shelf.faces[id] else { return false }
        let card = HubTileCard(face, in: model, sources: sources)
        return studio.shoot(id, HubTileStage(model: model, card: card, size: size), size: size, beside: window, waits: cards[id] != nil) { [weak self] image, isWhole in
            guard let self else { return }
            cards.keep(TilePicture(subject: card, size: size, isWhole: isWhole, image: image), of: id, sparing: near)
            changed(id)
            prepare()
        }
    }

    private func follow() -> [String: HubTileCard] {
        if let due { return due }
        watch += 1
        let current = watch
        let next = withObservationTracking {
            shelf.faces.mapValues { HubTileCard($0, in: model, sources: sources) }
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.watch == current else { return }
                self.due = nil
                self.prepare()
            }
        }
        due = next
        return next
    }
}
