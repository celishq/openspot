import Foundation
import Observation

@MainActor @Observable
public final class LookStudio {
    public let shelf: SkinShelf
    @ObservationIgnored private unowned let model: SpotsModel

    init(model: SpotsModel) {
        self.model = model
        let host = model.host
        shelf = SkinShelf(
            folder: model.files.skins, looks: model.files.looks, config: model.files.config,
            labels: host.pictureLabels,
            wear: { [weak model] in model?.wear($0) },
            wearSpots: { [weak model] in model?.wear(spots: $0) },
            lift: host.pictureLift
        )
        shelf.show = { [weak host] id, skin in host?.show(skin, on: id) }
    }

    public func open(picture: URL?) async -> Bool {
        await shelf.read()
        if let picture, await !shelf.take(picture) { return false }
        return model.openSettings(at: .look)
    }

    public func edit(spot: String) async -> Bool {
        guard model.entry(spot) != nil else { return false }
        await shelf.read()
        guard model.openSettings(at: .look) else { return false }
        model.pickLook(spot)
        return true
    }

    public func aimAtPanel() async {
        await shelf.read()
        if shelf.target != .panel { await shelf.aim(at: .panel) }
    }

    public func aim(at target: LookTarget) async {
        await shelf.read()
        await shelf.aim(at: target)
    }

    public func colours(of target: LookTarget, isDark: Bool, to hexes: [LookColourRole: String]) async {
        let colours = hexes.compactMapValues { ThemeColor(text: $0) }
        guard !colours.isEmpty else { return }
        await aim(at: target)
        if shelf.skin == nil || shelf.follows { await shelf.newLook() }
        guard var next = shelf.skin, shelf.target == target else { return }
        for (role, colour) in colours {
            next.colours.set(role, isDark: isDark, to: role.cardColour(colour))
        }
        shelf.change(next)
    }

    public func material(of target: LookTarget, to material: Skin.Material) async {
        await aim(at: target)
        if shelf.skin == nil || shelf.follows { await shelf.newLook() }
        guard var next = shelf.skin, shelf.target == target else { return }
        next.material = material
        shelf.change(next)
    }

    public private(set) var isAlone = false
    @ObservationIgnored private var focused: (spot: String, frame: LookFrame?)?
    @ObservationIgnored private var tried: (spot: String, looks: [String: CardLookChoice])?

    public var isTrying: Bool {
        tried != nil
    }

    public var target: LookTarget? {
        guard let focused else { return nil }
        guard isAlone, let frame = focused.frame else { return .card(focused.spot) }
        return .card(focused.spot, on: frame)
    }

    public func focus(_ spot: String, on frame: LookFrame?) {
        let isOwn = frame.flatMap { LookTarget.card(spot, on: $0).id }.map { shelf.panel?.cardLooks[$0] != nil } ?? false
        let alone = focused?.spot == spot && frame != nil && (isOwn || isAlone)
        focused = (spot, frame)
        if isAlone != alone { isAlone = alone }
    }

    public func apply(alone: Bool) async {
        guard let focused, let frame = focused.frame, isAlone != alone else { return }
        isAlone = alone
        guard tried != nil else { return }
        await shelf.carryingTry {
            if alone {
                await aim(at: .card(focused.spot, on: frame))
                if shelf.follows { await shelf.newLook() }
            } else {
                await shelf.aim(at: .card(focused.spot))
                await shelf.dropSizes(of: focused.spot)
            }
        }
    }

    public var canReset: Bool {
        guard let target, let id = target.id, let looks = shelf.panel?.cardLooks else { return false }
        guard target.id == target.spot else { return looks[id] != nil }
        return looks.keys.contains { LookTarget($0).spot == id }
    }

    public func reset() async {
        guard let target else { return }
        if target.id == target.spot {
            await useAll(target)
        } else {
            await aim(at: target)
            await shelf.follow()
        }
    }

    public func startTry(of spot: String) async {
        tried = (spot, shelf.panel?.cardLooks.filter { LookTarget($0.key).spot == spot } ?? [:])
        if let target, shelf.target != target { await aim(at: target) }
        if shelf.follows { await shelf.newLook() }
        await shelf.hold()
    }

    public func endTry(keeps: Bool) async {
        guard let tried else { return shelf.release(keeps: keeps) }
        self.tried = nil
        shelf.release(keeps: keeps)
        if !keeps { await shelf.restore(looks: tried.looks, of: tried.spot) }
    }

    public func useAll(_ target: LookTarget) async {
        await aim(at: target)
        await shelf.follow()
        if let spot = target.spot { await shelf.dropSizes(of: spot) }
    }

    public func warm(theme name: String) {
        guard let skin = shelf.list.themed[name] else { return }
        let (looks, host) = (model.files.looks, model.host)
        Task {
            let cards = await Task.detached { Skin.readCardLooks(of: skin, in: looks) }.value
            await host.warm(skin, cards: cards)
        }
    }

    @discardableResult
    public func ensurePanel() async -> SkinShelf {
        await aimAtPanel()
        if shelf.panel == nil {
            await shelf.newSkin()
            if let theme = model.settingsBook.lookInUse?.name, var panel = shelf.panel {
                panel.theme = theme
                shelf.change(panel)
            }
        }
        return shelf
    }

    public func wear(picture: URL) async {
        _ = await ensurePanel().wear(picture: picture)
    }
}
