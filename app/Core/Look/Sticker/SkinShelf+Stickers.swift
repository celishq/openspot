import Foundation

extension SkinShelf {
    public func addSticker(_ picture: URL, part: SkinSticker.Part = .field, x: Double = 0.5, y: Double = 0, on frame: LookFrame? = nil) async -> Bool {
        guard !isReading else { return false }
        if skin == nil, await !makeRoom(named: picture.deletingPathExtension().lastPathComponent) { return false }
        guard let next = skin else { return false }
        isReading = true
        fault = nil
        defer { isReading = false }
        let folder = next.folder
        let lifted = await Task.detached { Self.isPhoto(picture) ? Self.place(of: picture, as: "png", in: folder) : nil }.value
        let copy: URL?
        if let lifted, await lift(picture, lifted) {
            copy = lifted
        } else {
            copy = await Task.detached(operation: { try? Self.copy(picture, into: folder) }).value
        }
        guard let copy else {
            return refuse("Openspot cannot copy the picture \(picture.lastPathComponent).")
        }
        await Task.detached { SkinFileKind.sticker.mark(copy) }.value
        guard var latest = skin, latest.folder == next.folder else { return false }
        let sticker = SkinSticker(picture: copy, part: part, x: x, y: y)
        latest.stickers.append(frame.map { sticker.only(on: $0) } ?? sticker)
        change(latest)
        return true
    }

    public func trash(sticker: URL) async {
        let root = SkinList.root(of: sticker)
        let isIt = { (picture: URL) in SkinList.root(of: picture) == root }
        var shown = list
        shown.stickers.removeAll(where: isIt)
        hold(shown)
        if isHeld, var tried = skin, tried.stickers.contains(where: { isIt($0.picture) }) {
            tried.stickers.removeAll { isIt($0.picture) }
            change(tried)
        }
        await save()
        let (folder, looks) = (folder, looksFolder)
        await Task.detached { Self.trash(sticker: sticker, in: [folder, looks]) }.value
        await rereadWorn()
        await read()
    }

    nonisolated static func trash(sticker: URL, in bases: [URL]) {
        let files = FileManager.default, root = SkinList.root(of: sticker)
        let isIt = { (picture: URL) in SkinList.root(of: picture) == root }
        for base in bases {
            for place in (try? files.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)) ?? [] {
                guard var skin = try? Skin(folder: place) else { continue }
                let placed = skin.stickers.map(\.picture).filter(isIt)
                if !placed.isEmpty {
                    skin.stickers.removeAll { isIt($0.picture) }
                    try? skin.write()
                }
                let marked = SkinFileKind.sticker.read(in: place).map { place.appendingPathComponent($0) }.filter(isIt)
                for file in Set(placed + marked) where file.deletingLastPathComponent().standardizedFileURL == place.standardizedFileURL {
                    try? files.trashItem(at: file, resultingItemURL: nil)
                    SkinFileKind.sticker.unmark(file)
                }
            }
        }
    }

    public func cutBackground(of id: String) async -> String? {
        guard let next = skin, !isReading, let sticker = next.stickers.first(where: { $0.id == id }) else { return nil }
        isReading = true
        fault = nil
        defer { isReading = false }
        let (folder, picture) = (next.folder, sticker.picture)
        let place = await Task.detached { Self.place(of: picture, as: Self.isMoving(picture) ? "gif" : "png", in: folder) }.value
        guard await lift(picture, place) else {
            _ = refuse("Openspot found no subject to cut out of \(picture.lastPathComponent).")
            return nil
        }
        await Task.detached { SkinFileKind.sticker.mark(place) }.value
        guard var latest = skin, latest.folder == next.folder, let index = latest.stickers.firstIndex(where: { $0.id == id }) else { return nil }
        latest.stickers[index] = latest.stickers[index].with(picture: place)
        change(latest)
        return place.lastPathComponent
    }

    nonisolated static func make(stickersNamed title: String, in folder: URL) throws -> Skin {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let place = room(named: title, kind: Skin.kind, in: folder)
        try files.createDirectory(at: place, withIntermediateDirectories: false)
        let skin = Skin(stickersIn: place)
        try skin.write()
        return skin
    }

    func makeRoom(named title: String) async -> Bool {
        guard let spot = target.id else {
            let folder = folder
            guard let made = await Task.detached(operation: { try? Self.make(stickersNamed: title, in: folder) }).value else {
                return refuse("Openspot cannot make a skin in \(folder.path).")
            }
            await put(on: made)
            return skin != nil
        }
        let looks = looksFolder
        let base = follows ? skin ?? panel : nil
        guard let made = await Task.detached(operation: { try? Self.makeLook(in: looks, from: base) }).value else {
            return refuse("Openspot cannot make a look in \(looks.path).")
        }
        await choose(.worn(made.name), for: spot)
        return skin != nil
    }
}
