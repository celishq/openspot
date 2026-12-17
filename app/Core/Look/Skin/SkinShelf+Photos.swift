import CoreGraphics
import Foundation
import ImageIO

extension SkinShelf {
    public func trash(photo: URL) async {
        let roots = [folder, looksFolder]
        await Task.detached { Self.trash(photo: photo, in: roots) }.value
        await refresh()
    }

    nonisolated static func trash(photo: URL, in roots: [URL]) {
        let files = FileManager.default, root = SkinList.root(of: photo)
        for base in roots {
            for place in (try? files.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)) ?? [] {
                guard let skin = try? Skin(folder: place) else { continue }
                let used = Set(([skin.picture] + skin.stickers.map(\.picture)).compactMap { $0?.lastPathComponent })
                for file in (try? files.contentsOfDirectory(at: place, includingPropertiesForKeys: nil)) ?? [] where file.pathExtension != "toml" && !used.contains(file.lastPathComponent) && SkinList.root(of: file) == root {
                    try? files.trashItem(at: file, resultingItemURL: nil)
                }
            }
        }
    }

    public func wear(picture: URL) async -> Bool {
        guard skin != nil || target != .panel else { return await take(picture) }
        guard !isReading else { return true }
        if skin == nil, await !makeRoom(named: picture.deletingPathExtension().lastPathComponent) { return false }
        guard let next = skin else { return false }
        isReading = true
        fault = nil
        defer { isReading = false }
        let folder = next.folder
        let isFirst = next.picture == nil
        async let read = isFirst ? Task.detached(operation: { SkinAtlas.readFacts(of: picture) }).value : nil
        let copy = await Task.detached(operation: { () -> URL? in
            guard SkinAtlas.readPhoto(picture, pixels: 64) != nil else { return nil }
            return try? Self.keep(picture, in: folder)
        }).value
        let facts = await read
        guard let copy else { return refuse("Openspot cannot read the picture \(picture.lastPathComponent).") }
        guard var latest = skin, latest.folder == folder else { return false }
        latest.wear(copy, guess: facts.map { SkinGuess(facts: $0, labels: [:]) })
        change(latest)
        if let facts { refine(copy, of: picture, facts: facts) }
        return true
    }

    public func settle() async {
        await refining?.value
    }

    func refine(_ worn: URL, of picture: URL, facts: SkinTexture.Facts) {
        let mark = edits
        refining = Task { [weak self, labels] in
            let words = await labels(picture)
            guard let self, edits == mark, var latest = skin, latest.picture == worn else { return }
            let guess = SkinGuess(facts: facts, labels: words)
            latest.material = guess.material
            latest.lay = guess.lay
            latest.take(guess)
            change(latest)
        }
    }

    public func takeOffPicture() {
        guard var next = skin, next.picture != nil else { return }
        next.wear(nil, guess: nil)
        change(next)
    }

    public func take(_ picture: URL) async -> Bool {
        guard !isReading else { return true }
        isReading = true
        fault = nil
        defer { isReading = false }
        await save()
        let folder = folder
        guard let guess = await guess(of: picture) else { return refuse("Openspot cannot read the picture \(picture.lastPathComponent).") }
        let made = await Task.detached { try? Self.make(of: picture, guess: guess, in: folder) }.value
        guard let made else { return refuse("Openspot cannot copy the picture \(picture.lastPathComponent).") }
        target = .panel
        await put(on: made)
        return true
    }

    func guess(of picture: URL) async -> SkinGuess? {
        async let facts = Task.detached(operation: { SkinAtlas.readFacts(of: picture) }).value
        async let words = labels(picture)
        guard let facts = await facts else { return nil }
        return SkinGuess(facts: facts, labels: await words)
    }

    nonisolated static func keep(_ picture: URL, in folder: URL) throws -> URL {
        if picture.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL { return picture }
        let kind = picture.pathExtension.isEmpty ? "png" : picture.pathExtension.lowercased()
        let same = folder.appendingPathComponent("\(picture.deletingPathExtension().lastPathComponent).\(kind)")
        if FileManager.default.contentsEqual(atPath: same.path, andPath: picture.path) { return same }
        return try copy(picture, into: folder)
    }

    nonisolated static func copy(_ picture: URL, into folder: URL) throws -> URL {
        let place = place(of: picture, as: picture.pathExtension.isEmpty ? "png" : picture.pathExtension.lowercased(), in: folder)
        try FileManager.default.copyItem(at: picture, to: place)
        return place
    }

    nonisolated static func place(of picture: URL, as kind: String, in folder: URL) -> URL {
        let title = picture.deletingPathExtension().lastPathComponent.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return FreeName(title.isEmpty ? "sticker" : title).first(in: folder, kind: kind)
    }

    nonisolated static func isMoving(_ picture: URL) -> Bool {
        guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil) else { return false }
        return CGImageSourceGetCount(source) > 1
    }

    nonisolated static func isPhoto(_ picture: URL) -> Bool {
        guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil), CGImageSourceGetCount(source) == 1 else { return false }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        return properties?[kCGImagePropertyHasAlpha] as? Bool != true
    }

    nonisolated static func make(of picture: URL, guess: SkinGuess, in folder: URL) throws -> Skin {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let place = room(named: picture.deletingPathExtension().lastPathComponent, kind: Skin.kind, in: folder)
        try files.createDirectory(at: place, withIntermediateDirectories: false)
        do {
            let copy = place.appendingPathComponent("photo.\(picture.pathExtension.isEmpty ? "png" : picture.pathExtension.lowercased())")
            try files.copyItem(at: picture, to: copy)
            let skin = Skin(picture: copy, guess: guess)
            try skin.write()
            return skin
        } catch {
            try? files.removeItem(at: place)
            throw error
        }
    }
}
