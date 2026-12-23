import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class TilePictures {
    private static let cardBytes = 16 << 20
    private static let labelBytes = 24 << 20
    private static let pause = Duration.milliseconds(16)

    let rest = ScrollRest()
    private let model: SpotsModel
    private let shelf: TileShelf
    private weak var board: NSView?
    private let changed: (String) -> Void
    private lazy var studio = CardStudio(rest: rest)
    private let sources = TileSources()
    private var cards = TileCache<String, TilePicture<TileCard>>(limit: cardBytes, bytes: \.bytes)
    private var labels = TileCache<String, TilePicture<TileLabel>>(limit: labelBytes, bytes: \.bytes)
    private var chosen: Set<String> = []
    private var lifted: String?
    private var due: [String: TileCard]?
    private var watch = 0
    private var ahead: Task<Void, Never>?

    init(model: SpotsModel, shelf: TileShelf, board: NSView, changed: @escaping (String) -> Void) {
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

    func card(of id: String) -> TilePicture<TileCard>? {
        cards[id]
    }

    func label(of id: String, sparing near: [String]) -> TilePicture<TileLabel>? {
        guard let board, let window = board.window, let label = label(of: id) else { return nil }
        if let kept = labels[id], kept.shows(label, size: label.size) { return kept }
        var image: CGImage?
        board.effectiveAppearance.performAsCurrentDrawingAppearance {
            image = LayerPicture(size: label.size, in: window).image { label.draw() }
        }
        guard let image else { return nil }
        let picture = TilePicture(subject: label, size: label.size, image: image)
        labels.keep(picture, of: id, sparing: near)
        return picture
    }

    func empty() {
        studio.end()
        cards.empty()
        labels.empty()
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
                    if lacksCard(next, due) ? shoot(next) : label(of: next, sparing: near) != nil { isDrawn = true }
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
        guard let board, let first = shelf.tiles.keys.first, let size = shelf.grid.frame(of: first)?.size else { return [] }
        let scale = board.window?.backingScaleFactor ?? 1
        let card = Int(size.width * scale * shelf.cardArea.height * scale) * 4
        guard card > 0 else { return [] }
        let count = min(Self.cardBytes / card, Self.labelBytes / (Int(size.width * scale * size.height * scale) * 4))
        return shelf.nearest(to: board.visibleRect.midY, count: count)
    }

    private func label(of id: String) -> TileLabel? {
        guard let tile = shelf.tiles[id], let size = shelf.grid.frame(of: id)?.size else { return nil }
        return TileLabel(tile: tile, size: size, look: TileLook(isPicked: chosen.contains(id), isLifted: lifted == id))
    }

    private func lacksDrawing(_ id: String) -> Bool {
        guard let label = label(of: id) else { return false }
        return labels[id]?.shows(label, size: label.size) != true
    }

    private func lacksCard(_ id: String, _ due: [String: TileCard]) -> Bool {
        !studio.isShooting(id) && cards[id]?.shows(due[id], size: shelf.cardArea) != true
    }

    @discardableResult
    private func shoot(_ id: String) -> Bool {
        let size = shelf.cardArea
        guard let window = board?.window, size.width > 0, let tile = shelf.tiles[id] else { return false }
        let card = TileCard(tile, in: model, sources: sources)
        return studio.shoot(id, TileFace(card: card, size: size), size: size, beside: window, waits: cards[id] != nil) { [weak self] image, isWhole in
            guard let self else { return }
            cards.keep(TilePicture(subject: card, size: size, isWhole: isWhole, image: image), of: id, sparing: near)
            changed(id)
            prepare()
        }
    }

    private func follow() -> [String: TileCard] {
        if let due { return due }
        watch += 1
        let current = watch
        let next = withObservationTracking {
            shelf.tiles.mapValues { TileCard($0, in: model, sources: sources) }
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
