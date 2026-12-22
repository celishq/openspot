import CoreGraphics
import Foundation
import ImageIO

extension ThemeShelf {
    public func addSticker(_ picture: URL, part: SkinSticker.Part = .field, x: Double = 0.5, y: Double = 0, on frame: LookFrame? = nil) async -> Bool {
        guard !isReading, await takeOwnTheme(), let next = skin, let place = surfaces?.pictures else { return false }
        isReading = true
        fault = nil
        defer { isReading = false }
        let lifted = await Task.detached { Self.isPhoto(picture) }.value ? await lifted(from: picture, as: "png") : nil
        let library = library, taken = Set(next.stickers.map(\.id))
        let copy = await Task.detached { () -> URL? in
            defer { lifted.map(Self.drop) }
            guard let kept = try? library.add(lifted ?? picture, as: .stickers) else { return nil }
            return try? PictureLibrary.copy(kept, into: place, avoiding: taken)
        }.value
        guard let copy else { return refuse("Openspot cannot copy the picture \(picture.lastPathComponent).") }
        guard var latest = skin, latest.isSame(as: next) else { return false }
        let sticker = SkinSticker(picture: copy, part: part, x: x, y: y)
        latest.stickers.append(frame.map { sticker.only(on: $0) } ?? sticker)
        change(latest)
        await readList()
        return true
    }

    public func trash(sticker: URL) async {
        await trash(sticker) { $0.stickers.removeAll { $0 == sticker } }
    }

    public func rename(sticker id: String, to name: String) async -> String? {
        let title = PictureLibrary.title(from: name)
        guard !isReading, !isHeld, !title.isEmpty, let picture = skin?.stickers.first(where: { $0.id == id })?.picture,
              title != picture.deletingPathExtension().lastPathComponent else { return nil }
        isReading = true
        defer { isReading = false }
        let library = library
        let named = await Task.detached { () -> URL? in
            library.rename(sticker: picture, to: title)
            return try? PictureLibrary.copy(picture, named: title)
        }.value
        guard let named else { return nil }
        await changeSurfaces { $0.swapSticker(picture, for: named) }
        await readList()
        return named.lastPathComponent
    }

    private func lifted(from picture: URL, as kind: String) async -> URL? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-sticker-\(UUID().uuidString)", isDirectory: true)
        let place = folder.appendingPathComponent("\(picture.deletingPathExtension().lastPathComponent).\(kind)")
        guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return nil }
        guard await lift(picture, place) else {
            try? FileManager.default.removeItem(at: folder)
            return nil
        }
        return place
    }

    private nonisolated static func drop(_ lifted: URL) {
        try? FileManager.default.removeItem(at: lifted.deletingLastPathComponent())
    }

    private nonisolated static func isPhoto(_ picture: URL) -> Bool {
        guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil), CGImageSourceGetCount(source) == 1 else { return false }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        return properties?[kCGImagePropertyHasAlpha] as? Bool != true
    }
}
