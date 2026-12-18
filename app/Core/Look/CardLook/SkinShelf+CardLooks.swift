import Foundation

extension SkinShelf {
    public func target(of spot: String, on frame: LookFrame?) -> LookTarget {
        guard let frame, frame != .menu else { return .card(spot) }
        let sized = LookTarget.card(spot, on: frame)
        return sized.id.flatMap { panel?.cardLooks[$0] } == nil ? .card(spot) : sized
    }

    public func follow() async {
        guard let spot = target.id, target != .everyCard else { return }
        await save()
        await choose(nil, for: spot)
    }

    func own(_ edited: Skin, for spot: String) async {
        follows = false
        let looks = looksFolder
        guard let made = await Task.detached(operation: { try? Self.makeLook(in: looks, from: edited) }).value else {
            _ = refuse("Openspot cannot make a look in \(looks.path).")
            return
        }
        await choose(.worn(made.name), for: spot)
    }

    public func dropSizes(of spot: String) async {
        let sized = "\(spot)\(LookTarget.frameMark)"
        guard panel?.cardLooks.keys.contains(where: { $0.hasPrefix(sized) }) == true else { return }
        await save()
        await changePanel { panel in panel.cardLooks = panel.cardLooks.filter { !$0.key.hasPrefix(sized) } }
        await read()
    }

    public func restore(looks: [String: CardLookChoice], of spot: String) async {
        let now = panel?.cardLooks.filter { LookTarget($0.key).spot == spot } ?? [:]
        guard now != looks else { return }
        await save()
        await changePanel { panel in
            panel.cardLooks = panel.cardLooks.filter { LookTarget($0.key).spot != spot }.merging(looks) { $1 }
        }
        await read()
    }

    public func applyToAll() async {
        guard let spot = target.id, target != .everyCard, let skin, skin.isLook else { return }
        await save()
        let name = skin.name
        await changePanel { panel in
            panel.cardLook = name
            panel.cardLooks[spot] = nil
        }
        await read()
    }

    public func wear(look folder: URL?) async {
        guard let spot = target.id else { return }
        await save()
        await choose(folder.map { .worn(Skin.name(of: $0)) } ?? .plain, for: spot)
    }

    public func newLook() async {
        guard let spot = target.id, !isReading else { return }
        await save()
        let looks = looksFolder
        let base = follows ? skin ?? panel : nil
        guard let made = await Task.detached(operation: { try? Self.makeLook(in: looks, from: base) }).value else {
            _ = refuse("Openspot cannot make a look in \(looks.path).")
            return
        }
        await choose(.worn(made.name), for: spot)
    }

    public func rename(look: URL, to title: String) async -> Bool {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let old = Skin.name(of: look)
        guard Skin.holds(name), name != old, list.cardLooks.contains(look) else { return false }
        await save()
        let place = looksFolder.appendingPathComponent("\(name).\(Skin.lookKind)", isDirectory: true)
        let moved = await Task.detached { () -> Bool in
            guard !FileManager.default.fileExists(atPath: place.path) else { return false }
            return (try? FileManager.default.moveItem(at: look, to: place)) != nil
        }.value
        guard moved else { return refuse("A look named \(name) is already there.") }
        await relink(old, to: name)
        return true
    }

    public func delete(look: URL) async {
        guard list.cardLooks.contains(look) else { return }
        await save()
        _ = await Task.detached { try? FileManager.default.trashItem(at: look, resultingItemURL: nil) }.value
        await relink(Skin.name(of: look), to: nil)
    }

    func relink(_ old: String, to name: String?) async {
        let (config, folder, looks) = (config, folder, looksFolder)
        let (found, spots) = await Task.detached { () -> (SkinList, [String: Skin?]) in
            Self.relink(old, to: name, in: folder)
            if let worn = Skin.worn(in: config.read()), worn.folder.deletingLastPathComponent().standardizedFileURL != folder.standardizedFileURL {
                Self.relink(old, to: name, of: worn)
            }
            let panel = Skin.worn(in: config.read())
            return (Self.scan(folder, looks: looks, with: panel), Skin.readCardLooks(of: panel, in: looks))
        }.value
        edits += 1
        hold(found)
        wearSpots(spots)
        await read()
    }

    nonisolated static func relink(_ old: String, to name: String?, in folder: URL) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for found in names where found.hasSuffix(".\(Skin.kind)") {
            guard let skin = try? Skin(folder: folder.appendingPathComponent(found, isDirectory: true)) else { continue }
            relink(old, to: name, of: skin)
        }
    }

    nonisolated static func relink(_ old: String, to name: String?, of skin: Skin) {
        var next = skin
        if next.cardLook == old { next.cardLook = name }
        for (spot, choice) in next.cardLooks where choice == .worn(old) {
            next.cardLooks[spot] = name.map { .worn($0) }
        }
        if next != skin { try? next.write() }
    }

    func choose(_ choice: CardLookChoice?, for spot: String) async {
        await changePanel { panel in
            if LookTarget(spot) == .everyCard {
                if case .worn(let name)? = choice { panel.cardLook = name } else { panel.cardLook = nil }
            } else {
                panel.cardLooks[spot] = choice
            }
        }
        await read()
    }

    nonisolated static func makeLook(in folder: URL, from base: Skin?) throws -> Skin {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let place = room(named: "Look", kind: Skin.lookKind, in: folder, counts: true)
        try files.createDirectory(at: place, withIntermediateDirectories: false)
        var look = Skin(stickersIn: place)
        look.lay = .cards
        if let base {
            look = base.look(in: place, picture: try base.picture.map { try copy($0, into: place) })
            look.stickers = try base.stickers.map { sticker in
                let kept = try copy(sticker.picture, into: place)
                SkinFileKind.sticker.mark(kept)
                return sticker.with(picture: kept)
            }
        }
        try look.write()
        return look
    }
}
