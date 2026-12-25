import Foundation
import ImageIO

struct Clipboard {
    static let heldLength = 1_000_000
    static let secretHold: TimeInterval = 60
    static let pasteHold: TimeInterval = 0.5
    static let copyPause: TimeInterval = 0.01
    static let changed = "The clipboard changed since the panel opened. Copy it again, then hand it on."

    static var thumbnailPixels: Int { Int((SpotTokens.menuHeadBandSize.width * SpotTokens.pictureScale).rounded(.up)) }

    let board: any MacClipboard

    func copy(bytes: Data) throws {
        if let format = PictureFormat(bytes: bytes) {
            try board.copy(picture: bytes, format: format)
        } else if !bytes.isEmpty {
            try board.copy(text: String(decoding: bytes, as: UTF8.self))
        }
    }

    func lend(secret text: String, loans: ClipboardLoans) async throws {
        await loans.take()
        let isSecretHeld = board.types().contains(ClipboardContents.concealedType)
        let lent = try await lend(.text(text), marked: ClipboardContents.secretTypes, loans: loans)
        await loans.keep(secret: ClipboardLoan(kept: isSecretHeld ? [] : lent.kept, count: lent.count), on: board)
    }

    func paste(_ value: Pasted, loans: ClipboardLoans) async throws {
        await loans.take()
        await loans.lent(try await lend(value, marked: [ClipboardContents.transientType], loans: loans), on: board)
        do {
            try board.paste()
        } catch {
            await loans.end()
            throw error
        }
        await loans.hold()
    }

    func selection(loans: ClipboardLoans, clock: RunClock) async -> String? {
        await loans.take()
        guard let loan = try? await lend(.text(""), marked: [ClipboardContents.transientType], loans: loans) else { return nil }
        await loans.lent(loan, on: board)
        let copied = (try? board.copySelection()) == nil ? loan.count : await count(after: loan.count, clock: clock)
        let text = copied == loan.count ? nil : board.text()
        await loans.end(at: copied)
        return text
    }

    private func lend(_ value: Pasted, marked types: Set<String>, loans: ClipboardLoans) async throws -> ClipboardLoan {
        do {
            return try board.lend(value, marked: types)
        } catch {
            await loans.release()
            throw error
        }
    }

    private func count(after start: Int, clock: RunClock) async -> Int {
        let deadline = clock.now().addingTimeInterval(Self.pasteHold)
        while board.count() == start, clock.now() < deadline {
            try? await clock.sleep(.seconds(Self.copyPause), nil)
        }
        return board.count()
    }

    func value(count: Int, images: URL) -> Thing? {
        let value = read(count: count, images: images)
        return board.count() == count ? value : nil
    }

    func whole(of value: Thing, copy: ClipboardCopy) throws -> Thing? {
        guard board.count() == copy.count else { return nil }
        guard let image = copy.image else { return autoreleasepool { Thing(.text(board.text()), title: value.title, app: value.app, icon: value.icon) } }
        let folder = image.deletingLastPathComponent()
        for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where old.lastPathComponent != image.lastPathComponent && old != copy.thumbnail {
            try? FileManager.default.removeItem(at: old)
        }
        guard let data = try picture(of: copy) else { return nil }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: image, options: .atomic)
        } catch {
            throw SpotError.fault("Openspot could not save the copied image. Copy it again.")
        }
        return value
    }

    func picture(of copy: ClipboardCopy) throws -> Data? {
        guard board.count() == copy.count else { return nil }
        guard let data = autoreleasepool(invoking: { board.image() }) else { throw SpotError.fault("Openspot cannot find the copied image. Copy it again.") }
        return data
    }

    private static func save(_ thumbnail: Data, as file: URL) -> URL? {
        let folder = file.deletingLastPathComponent()
        for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where old.lastPathComponent.hasSuffix(" preview.png") {
            try? FileManager.default.removeItem(at: old)
        }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try thumbnail.write(to: file, options: .atomic)
            return file
        } catch {
            return nil
        }
    }

    static func thumbnail(of data: Data) -> (png: Data, size: CGSize)? {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: thumbnailPixels] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        let png = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? (png as Data, CGSize(width: image.width, height: image.height)) : nil
    }

    private func read(count: Int, images: URL) -> Thing? {
        switch ClipboardContents(of: board) {
        case .none:
            return nil
        case .files(let urls):
            return Thing(files: FileKinds.Disk().read(urls.map(\.path)))
        case .image(let kind):
            let file = images.appendingPathComponent("Copied image \(count).\(kind)")
            let made = autoreleasepool { board.image().flatMap(Self.thumbnail) }
            let thumbnail = made.flatMap { Self.save($0.png, as: images.appendingPathComponent("Copied image \(count) preview.png")) }
            let stamp = FileKinds.Stamp(size: nil, modified: nil, pixels: thumbnail == nil ? nil : made?.size)
            return Thing(.files(FileKinds([file.path], kinds: [file.path: .file], stamps: [file.path: stamp])), title: "Copied image", rest: .clipboard(ClipboardCopy(count: count, image: file, thumbnail: thumbnail)))
        case .text:
            return autoreleasepool { Self.held(board.text(), count: count) }
        }
    }

    static func link(in text: String) -> String? {
        let line = text.trimmingCharacters(in: .newlines)
        return (line.hasPrefix("https://") || line.hasPrefix("http://")) && !line.contains(where: \.isWhitespace) ? line : nil
    }

    private static func held(_ text: String, count: Int) -> Thing? {
        guard text.contains(where: { !$0.isWhitespace }) else { return nil }
        guard text.utf8.count > heldLength else {
            return link(in: text).map { Thing(url: $0) } ?? Thing(text: text, title: "Copied text")
        }
        return Thing(.text(String(text.prefix(heldLength))), title: "Copied text", rest: .clipboard(ClipboardCopy(count: count, image: nil)))
    }
}
