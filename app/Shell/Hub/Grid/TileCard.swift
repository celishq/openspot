import Foundation
import OpenspotCore

@MainActor
struct TileCard: Equatable {
    private struct Author: Equatable {
        let account: String?
        let chop: Chop?
    }

    let kind: HubListItem.Kind
    let size: SpotSize?
    let state: SpotState?
    let isOffPanel: Bool
    let isOff: Bool
    let times: [String: Double]
    private let libraries: [String: URL]
    private let author: Author?

    init(_ tile: Tile, in model: SpotsModel, sources: TileSources) {
        switch tile.kind {
        case .spot(let spot):
            let entry = model.entry(tile.id)
            kind = .spot(entry?.spot ?? spot)
            size = entry?.size ?? tile.size
            state = entry?.state ?? model.storeCard(of: spot, id: tile.id).state
            author = nil
        case .store:
            kind = tile.kind
            size = tile.card?.size ?? tile.size
            state = tile.card?.state
            author = nil
        case .page(.account):
            let book = model.settingsBook
            kind = tile.kind
            size = nil
            state = nil
            author = Author(account: book.account?.signedIn == true ? book.account?.id : nil, chop: book.author?.chop)
        case .page, .row:
            kind = tile.kind
            size = nil
            state = nil
            author = nil
        }
        isOffPanel = tile.isOffPanel
        isOff = tile.mark == .off
        times = Self.pictures(of: state).reduce(into: [:]) { $0[$1] = sources.times[$1] }
        libraries = Self.views(of: state).reduce(into: [:]) { $0[$1] = SpotViews.shared.libraries[$1] }
    }

    var pictures: Set<String> {
        Self.pictures(of: state)
    }

    private static func pictures(of state: SpotState?) -> Set<String> {
        guard let nodes = state?.face.nodes.values else { return [] }
        return Set(nodes.flatMap { node in
            if case .image(let path)? = node.part?.control { [path, node.icon?.image] } else { [node.icon?.image] }
        }.compactMap(\.self))
    }

    private static func views(of state: SpotState?) -> [String] {
        state?.face.nodes.values.compactMap(\.source) ?? []
    }
}
