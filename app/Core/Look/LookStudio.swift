import Foundation
import Observation

@MainActor @Observable
public final class LookStudio {
    public let shelf: ThemeShelf
    @ObservationIgnored private unowned let model: SpotsModel

    init(model: SpotsModel) {
        self.model = model
        let host = model.host
        shelf = ThemeShelf(
            themes: { [weak model, config = model.files.config] in model?.settingsBook.themes ?? ThemeFolder(config: config) },
            library: model.files.library,
            labels: host.pictureLabels,
            wear: { [weak model] in model?.wear($0) },
            wearSpots: { [weak model] in model?.wear(spots: $0) },
            lift: host.pictureLift, trash: model.files.trash
        )
        shelf.tookCopy = { [weak model] name, source in await model?.settingsBook.opened(copy: name, of: source) }
        shelf.show = { [weak host] id, skin in host?.show(skin, on: id) }
    }

    public func open(picture: URL?) async -> Bool {
        guard model.openSettings(at: .look) else { return false }
        guard let picture else {
            await editThemeInUse()
            return true
        }
        model.endLookPick()
        await aimAtPanel()
        await shelf.save()
        let book = model.settingsBook
        await book.read()
        await book.makeLook(from: book.lookInUse?.name)
        await shelf.read()
        return await shelf.wear(picture: picture)
    }

    private func editThemeInUse() async {
        let book = model.settingsBook
        await book.read()
        guard let used = book.lookInUse, book.lookEdit?.name != used.name else { return }
        await book.leaveLook()
        await book.edit(look: used.name)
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
        guard var next = shelf.skin, shelf.target == target else { return }
        for (role, colour) in colours {
            next.colours.set(role, isDark: isDark, to: role.cardColour(colour))
        }
        shelf.change(next)
    }

    public func material(of target: LookTarget, to material: Skin.Material) async {
        await aim(at: target)
        guard var next = shelf.skin, shelf.target == target else { return }
        next.material = material
        shelf.change(next)
    }

    public private(set) var isAlone = false
    @ObservationIgnored private var focused: (spot: String, frame: LookFrame?)?
    @ObservationIgnored private var tried: (spot: String, levels: [String: ThemeLevel])?

    public var isTrying: Bool {
        tried != nil
    }

    public var target: LookTarget? {
        guard let focused else { return nil }
        guard isAlone, let frame = focused.frame else { return .card(focused.spot) }
        return .card(focused.spot, on: frame)
    }

    public func pick(_ spot: String, on frame: LookFrame?, hasSizes: Bool) {
        focused = (spot, frame)
        let alone = hasSizes && frame != nil
        if isAlone != alone { isAlone = alone }
    }

    public func focus(_ spot: String, on frame: LookFrame?) {
        let isOwn = frame.flatMap { LookTarget.card(spot, on: $0).id }.map { shelf.own.contains($0) } ?? false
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
                if shelf.follows { await shelf.newLevel() }
            } else {
                await shelf.aim(at: .card(focused.spot))
                await shelf.dropSizes(of: focused.spot)
            }
        }
    }

    public var canReset: Bool {
        guard let target, let id = target.id else { return false }
        guard target.id == target.spot else { return shelf.own.contains(id) }
        return shelf.own.contains { LookTarget($0).spot == id }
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
        tried = (spot, shelf.levels(of: spot))
        if let target, shelf.target != target { await aim(at: target) }
        if shelf.follows { await shelf.newLevel() }
        await shelf.hold()
    }

    public func endTry(keeps: Bool) async {
        guard let tried else { return shelf.release(keeps: keeps) }
        self.tried = nil
        shelf.release(keeps: keeps)
        if !keeps { await shelf.restore(tried.levels, of: tried.spot) }
    }

    public func useAll(_ target: LookTarget) async {
        await aim(at: target)
        await shelf.follow()
        if let spot = target.spot { await shelf.dropSizes(of: spot) }
    }

    public func warm(theme name: String) {
        guard let surfaces = model.settingsBook.looks.first(where: { $0.name == name })?.surfaces, let panel = surfaces.panel else { return }
        let host = model.host
        Task { await host.warm(panel, cards: surfaces.cards) }
    }

    public func wear(picture: URL) async {
        await aimAtPanel()
        _ = await shelf.wear(picture: picture)
    }
}
