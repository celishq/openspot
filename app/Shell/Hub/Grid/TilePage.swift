import AppKit
import OpenspotCore
import SwiftUI

final class TilePage: NSView {
    private let model: SpotsModel
    private let shelf: TileShelf
    let board: TileBoard
    private var heads: [String: NSHostingController<TileHead>] = [:]

    init(model: SpotsModel, shelf: TileShelf) {
        self.model = model
        self.shelf = shelf
        board = TileBoard(model: model, shelf: shelf)
        super.init(frame: .zero)
        addSubview(board)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    func take(_ groups: [TileGroup]) {
        let titled = groups.filter { !$0.head.title.isEmpty }
        for (id, head) in heads where !titled.contains(where: { $0.id == id }) {
            head.view.removeFromSuperview()
            heads[id] = nil
        }
        for group in titled {
            let view = TileHead(model: model, group: group.head, isFirst: group.id == groups.first?.id)
            if let head = heads[group.id] { head.rootView = view } else { heads[group.id] = makeHead(view) }
        }
        fit(width: frame.width)
    }

    func fit(width: CGFloat) {
        let room = width - 2 * SpotTokens.hubMargin
        guard room > 0 else { return setFrameSize(CGSize(width: width, height: frame.height)) }
        shelf.lay(width: room, heads: heads.mapValues { $0.sizeThatFits(in: CGSize(width: room, height: .greatestFiniteMagnitude)).height })
        let grid = shelf.grid
        let corner = CGPoint(x: SpotTokens.hubMargin, y: SpotTokens.hubTileGap)
        for (id, head) in heads {
            guard let frame = grid.head(of: id) else { continue }
            head.view.frame = frame.offsetBy(dx: corner.x, dy: corner.y)
        }
        board.frame = CGRect(origin: corner, size: CGSize(width: room, height: grid.height))
        setFrameSize(CGSize(width: width, height: grid.height + 2 * corner.y))
        board.needsLayout = true
    }

    private func makeHead(_ view: TileHead) -> NSHostingController<TileHead> {
        let head = NSHostingController(rootView: view)
        head.sizingOptions = []
        addSubview(head.view)
        return head
    }
}
