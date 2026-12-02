import Foundation
@testable import OpenspotCore

extension SpotsModel {
    func reloadOnGrid() async throws {
        await reload()
        let unchosen = cards.filter { folder.isOwn($0.spot) && $0.state.isOnGrid && arrangement.isOnGrid(of: $0.id) == nil }.map(\.id)
        guard !unchosen.isEmpty else { return }
        _ = try files.config.change { config in
            for id in unchosen { config.arrangement.set(isOnGrid: true, of: id) }
        }
        await reload()
    }
}
