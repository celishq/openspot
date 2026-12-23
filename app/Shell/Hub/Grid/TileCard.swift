import Foundation
import OpenspotCore

@MainActor
struct TileCard: Equatable {
    let spot: Spot
    let size: SpotSize
    let state: SpotState?
    let isOffPanel: Bool
    let isOff: Bool
    let times: [String: Double]
    private let libraries: [String: URL]

    init(_ tile: Tile, in model: SpotsModel, sources: TileSources) {
        let entry = tile.isInStore ? nil : model.entry(tile.id)
        spot = entry?.spot ?? tile.spot
        size = entry?.size ?? tile.size
        state = tile.isInStore ? tile.card?.state : entry?.state ?? model.storeCard(of: tile.spot, id: tile.id).state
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
