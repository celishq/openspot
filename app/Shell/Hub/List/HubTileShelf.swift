import Observation
import OpenspotCore
import SwiftUI

@MainActor
@Observable
final class HubTileShelf {
    static let aheadPause = Duration.milliseconds(16)
    private static let stagedLimit = 120

    private(set) var staged: [HubTileFace] = []
    private(set) var stage = CGSize.zero
    @ObservationIgnored private(set) var sections: [HubGridLayout.Section] = []
    let laid = HubLaidGrid(HubGridLayout(sections: [], width: 0, words: HubTilePrint.words))
    @ObservationIgnored private(set) var faces: [String: HubTileFace] = [:]
    @ObservationIgnored private var groups: [HubTileGroup] = []

    func take(_ next: [HubTileGroup]) {
        guard next != groups else { return }
        groups = next
        faces = Dictionary(next.flatMap(\.tiles).map { ($0.id, $0) }) { first, _ in first }
        sections = next.map { group in
            .init(id: group.id, tiles: group.tiles.map { .init(id: $0.id, line: HubTilePrint.lineWidth(of: $0.line)) })
        }
    }

    var grid: HubGridLayout {
        laid.grid
    }

    func settle() {
        let size = CGSize(width: grid.tileWidth, height: SpotTokens.hubStage(width: grid.tileWidth))
        if size != stage { stage = size }
        let next = staged.compactMap { faces[$0.id] }
        if next != staged { staged = next }
    }

    func hasStage(_ id: String) -> Bool {
        staged.contains { $0.id == id }
    }

    func stage(_ ids: [String], around middle: CGFloat) {
        let added = ids.filter { !hasStage($0) }.compactMap { faces[$0] }
        guard !added.isEmpty else { return }
        let kept = staged.count + added.count <= Self.stagedLimit ? staged : Array(staged.sorted { distance($0.id, from: middle) < distance($1.id, from: middle) }.prefix(Self.stagedLimit - added.count))
        staged = kept + added
    }

    func distance(_ id: String, from middle: CGFloat) -> CGFloat {
        abs((grid.frame(of: id)?.midY ?? .infinity) - middle)
    }
}
