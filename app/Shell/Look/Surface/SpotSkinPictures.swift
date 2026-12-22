import Observation
import OpenspotCore
import SwiftUI

@MainActor @Observable
final class SpotSkinPictures {
    static let shared = SpotSkinPictures()
    private static let most = 6

    @ObservationIgnored private var kept: [SpotSkinPicture] = []
    @ObservationIgnored private var loads: [SkinAtlas.Key: Task<SpotSkinPicture?, Never>] = [:]

    func cached(_ key: SkinAtlas.Key) -> SpotSkinPicture? {
        kept.first { $0.key == key }
    }

    func keep(only key: SkinAtlas.Key?) {
        if kept.contains(where: { $0.key != key }) { kept.removeAll { $0.key != key } }
    }

    func picture(_ key: SkinAtlas.Key) async -> SpotSkinPicture? {
        if let picture = cached(key) {
            if kept.first?.key != key { kept = [picture] + kept.filter { $0.key != key } }
            return picture
        }
        if let load = loads[key] { return await load.value }
        let load = Task { await Self.read(key) }
        loads[key] = load
        let picture = await load.value
        loads[key] = nil
        if let picture { kept = [picture] + kept.filter { $0.key != key }.prefix(Self.most - 1) }
        return picture
    }

    private nonisolated static func read(_ key: SkinAtlas.Key) async -> SpotSkinPicture? {
        await Task.detached(priority: .userInitiated) {
            SkinAtlas.read(key).map { SpotSkinPicture(key: key, atlas: $0) }
        }.value
    }
}
