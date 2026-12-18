import AppKit
import Observation
import OpenspotCore
import SwiftUI

@MainActor @Observable
final class SpotSkinCoat {
    static let shared = SpotSkinCoat()

    private(set) var skin: Skin?
    private(set) var picture: SpotSkinPicture?
    var worn: SpotWornSkin? {
        guard let skin, skin.atlas(filling: Self.fill(of: skin)) == nil || picture != nil else { return nil }
        return SpotWornSkin(skin: skin, picture: picture)
    }

    private(set) var spots: [String: SpotWornSkin?] = [:]

    func own(of spot: String) -> SpotWornSkin?? {
        if let own = spots[spot] { return own }
        if LookTarget(spot).isCard, let every = spots[LookTarget.everyCardID] { return every }
        return nil
    }

    func worn(of spot: String?) -> SpotWornSkin? {
        worn(of: spot, on: nil)
    }

    func worn(of spot: String?, on frame: LookFrame?) -> SpotWornSkin? {
        guard let spot else { return worn }
        let sized = frame.flatMap { LookTarget.card(spot, on: $0).id }.flatMap { spots[$0] }
        guard let own = sized ?? own(of: spot), let own else { return worn }
        return own.lying(on: worn)
    }

    static func fill(of skin: Skin) -> HexColor? {
        let isDark = SpotTheme.isDark(NSApp.effectiveAppearance)
        let colours = SpotLoadedTheme.shared.painted
        return (skin.colours.colour(.background, isDark: isDark) ?? (isDark ? colours.dark : colours.light).background).sample
    }

    private func cardFill(of skin: Skin) -> HexColor? {
        self.skin?.picture == nil ? Self.fill(of: skin) : nil
    }

    func repaint() {
        if let skin, skin.picture == nil, skin.atlas(filling: Self.fill(of: skin)) != picture?.key { wear(skin) { _ in } }
        if worn?.hasSurface != true, sources.values.contains(where: { $0.map { $0.picture == nil && $0.material != .flat } ?? false }) { wear(spots: sources) }
    }

    func show(_ skin: Skin, on spot: String) {
        fresh.insert(spot)
        let next = skin.onOneCard
        guard let atlas = next.atlas(filling: cardFill(of: next)) else {
            spots[spot] = SpotWornSkin(skin: next, picture: nil)
            return
        }
        if let picture = SpotSkinPictures.shared.cached(atlas) {
            spots[spot] = SpotWornSkin(skin: next, picture: picture)
            return
        }
        Task { [weak self] in
            guard let picture = await SpotSkinPictures.shared.picture(atlas) else { return }
            self?.spots[spot] = SpotWornSkin(skin: next, picture: picture)
        }
    }

    func wear(spots next: [String: Skin?]) {
        sources = next
        let fills = next.compactMapValues { $0.flatMap { cardFill(of: $0) } }
        fresh = []
        spotLoad?.cancel()
        if let ready = held(spots: next, fills: fills) {
            if spots != ready { spots = ready }
            return
        }
        spotLoad = Task { [weak self] in
            var ready: [String: SpotWornSkin?] = [:]
            for (id, skin) in next {
                guard let skin = skin?.onOneCard else {
                    ready[id] = .some(nil)
                    continue
                }
                guard let atlas = skin.atlas(filling: fills[id]) else {
                    ready[id] = SpotWornSkin(skin: skin, picture: nil)
                    continue
                }
                if let picture = await SpotSkinPictures.shared.picture(atlas) { ready[id] = SpotWornSkin(skin: skin, picture: picture) }
            }
            guard let self, !Task.isCancelled else { return }
            for id in fresh { ready[id] = spots[id] }
            guard spots != ready else { return }
            spots = ready
        }
    }

    func gather(_ next: Skin?, spots: [String: Skin?]) async {
        for key in Self.keys(of: next, spots: spots) where gathered[key] == nil {
            if let picture = await SpotSkinPictures.shared.picture(key) { gathered[key] = picture }
        }
        await Self.loadStickers(of: next, spots: spots)
    }

    func warm(_ next: Skin?, spots: [String: Skin?]) async {
        for key in Self.keys(of: next, spots: spots) { _ = await SpotSkinPictures.shared.picture(key) }
        await Self.loadStickers(of: next, spots: spots)
    }

    private static func keys(of next: Skin?, spots: [String: Skin?]) -> [SkinAtlas.Key] {
        let isBare = next?.picture == nil
        let panel = next.flatMap { $0.atlas(filling: fill(of: $0)) }
        let cards = spots.values.compactMap { $0?.onOneCard }.compactMap { $0.atlas(filling: isBare ? fill(of: $0) : nil) }
        return [panel].compactMap { $0 } + cards
    }

    private static func loadStickers(of next: Skin?, spots: [String: Skin?]) async {
        let stickers = ([next] + spots.values).compactMap { $0 }.flatMap(\.stickers).map(\.picture)
        for picture in Set(stickers) { await SpotSkinStickerFrames.shared.load(picture) }
    }

    func dropGathered() {
        gathered = [:]
    }

    private func held(_ key: SkinAtlas.Key) -> SpotSkinPicture? {
        gathered[key] ?? SpotSkinPictures.shared.cached(key)
    }

    private func held(spots next: [String: Skin?], fills: [String: HexColor]) -> [String: SpotWornSkin?]? {
        var ready: [String: SpotWornSkin?] = [:]
        for (id, skin) in next {
            guard let skin = skin?.onOneCard else {
                ready[id] = .some(nil)
                continue
            }
            guard let atlas = skin.atlas(filling: fills[id]) else {
                ready[id] = SpotWornSkin(skin: skin, picture: nil)
                continue
            }
            guard let picture = held(atlas) else { return nil }
            ready[id] = SpotWornSkin(skin: skin, picture: picture)
        }
        return ready
    }

    @ObservationIgnored private var gathered: [SkinAtlas.Key: SpotSkinPicture] = [:]
    @ObservationIgnored private var sources: [String: Skin?] = [:]
    @ObservationIgnored private var fresh: Set<String> = []
    @ObservationIgnored private var load: Task<Void, Never>?
    @ObservationIgnored private var spotLoad: Task<Void, Never>?

    func wear(_ next: Skin?, then done: @escaping @MainActor (Bool?) -> Void) {
        load?.cancel()
        guard let next else {
            skin = nil
            picture = nil
            SpotSkinPictures.shared.keep(only: nil)
            done(nil)
            return
        }
        guard let atlas = next.atlas(filling: Self.fill(of: next)) else {
            if skin != next { skin = next }
            if picture != nil { picture = nil }
            done(nil)
            return
        }
        if let picture, picture.key == atlas {
            if skin != next { skin = next }
            done(atlas.picture == nil ? nil : picture.facts.isLight)
            return
        }
        if let ready = held(atlas) {
            skin = next
            picture = ready
            done(atlas.picture == nil ? nil : ready.facts.isLight)
            return
        }
        load = Task { [weak self] in
            let picture = await SpotSkinPictures.shared.picture(atlas)
            guard let self, !Task.isCancelled else { return }
            skin = picture == nil ? nil : next
            self.picture = picture
            done(atlas.picture == nil ? nil : picture?.facts.isLight)
        }
    }
}
