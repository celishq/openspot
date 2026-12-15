import Foundation
import OpenspotCore

@MainActor
struct HubTileCard: Equatable {
    private struct Author: Equatable {
        let account: String?
        let chop: Chop?
    }

    let kind: HubListItem.Kind
    let size: SpotSize?
    let state: SpotState?
    let times: [String: Double]
    private let libraries: [String: URL]
    private let author: Author?

    init(_ face: HubTileFace, in model: SpotsModel, sources: HubTileSources) {
        switch face.kind {
        case .spot(let spot):
            let entry = model.entry(face.id)
            kind = .spot(entry?.spot ?? spot)
            size = entry?.size ?? face.size
            state = entry?.state
            author = nil
        case .store:
            kind = face.kind
            size = face.card?.size ?? face.size
            state = face.card?.state
            author = nil
        case .page(.account):
            let book = model.settingsBook
            kind = face.kind
            size = nil
            state = nil
            author = Author(account: book.account?.signedIn == true ? book.account?.id : nil, chop: book.author?.chop)
        case .page, .row:
            kind = face.kind
            size = nil
            state = nil
            author = nil
        }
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
