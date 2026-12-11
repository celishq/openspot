import AppKit
import ApplicationServices
import OpenspotCore
import Synchronization

struct SpotClipboard: MacClipboard {
    let front: SpotFrontApp?

    init(front: SpotFrontApp? = nil) {
        self.front = front
    }

    static let accessibility = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    private static let vKey: CGKeyCode = 9
    private static let cKey: CGKeyCode = 8
    private static let activationChecks = 100
    private static let activationPause: useconds_t = 10_000
    private static let board = Mutex(())

    func copy(file url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { throw SpotError.fault("Openspot cannot find \(url.lastPathComponent).") }
        guard autoreleasepool(invoking: { Self.board.withLock { _ in Self.copy(url, to: .general) } }) else { throw SpotError.fault("Openspot could not copy \(url.lastPathComponent). Copy it from Finder instead.") }
    }

    func copy(picture: Data, format: PictureFormat) throws {
        let tiff = format == .tiff ? nil : NSImage(data: picture)?.tiffRepresentation
        let isCopied = autoreleasepool {
            Self.board.withLock { _ in
                let item = NSPasteboardItem()
                item.setData(picture, forType: NSPasteboard.PasteboardType(format.rawValue))
                if let tiff { item.setData(tiff, forType: .tiff) }
                NSPasteboard.general.clearContents()
                return NSPasteboard.general.writeObjects([item])
            }
        }
        guard isCopied else { throw SpotError.fault("Openspot could not copy the picture. Try again.") }
    }

    func copy(text: String) throws {
        let isCopied = Self.board.withLock { _ in
            NSPasteboard.general.clearContents()
            return NSPasteboard.general.setString(text, forType: .string)
        }
        guard isCopied else { throw SpotError.fault("Openspot could not copy the text. Try again.") }
    }

    func text() -> String {
        Self.board.withLock { _ in NSPasteboard.general.string(forType: .string) ?? "" }
    }

    func types() -> Set<String> {
        Self.board.withLock { _ in Set(NSPasteboard.general.types?.map(\.rawValue) ?? []) }
    }

    func files() -> [URL] {
        Self.board.withLock { _ in NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? [] }
    }

    func count() -> Int {
        Self.board.withLock { _ in NSPasteboard.general.changeCount }
    }

    func image() -> Data? {
        Self.board.withLock { _ in NSPasteboard.general.data(forType: .png) ?? NSPasteboard.general.data(forType: .tiff) }
    }

    func paste() throws {
        try post("v", code: Self.vKey, to: try target())
    }

    func copySelection() throws {
        try post("c", code: Self.cKey, to: try target())
    }

    func lend(_ value: Pasted, marked types: Set<String>) throws -> ClipboardLoan {
        if case .file(let url) = value, !FileManager.default.fileExists(atPath: url.path) { throw SpotError.fault("Openspot cannot find \(url.lastPathComponent).") }
        let loan = autoreleasepool { Self.board.withLock { _ in Self.put(value, marked: types) } }
        guard let loan else { throw SpotError.fault("Openspot could not copy that. Try again.") }
        return loan
    }

    func end(_ loan: ClipboardLoan) -> Int? {
        autoreleasepool {
            Self.board.withLock { _ in
                guard NSPasteboard.general.changeCount == loan.count else { return nil }
                NSPasteboard.general.clearContents()
                let items = loan.kept.map { types in
                    let item = NSPasteboardItem()
                    for (type, data) in types { item.setData(data, forType: NSPasteboard.PasteboardType(type)) }
                    return item
                }
                if !items.isEmpty { NSPasteboard.general.writeObjects(items) }
                return NSPasteboard.general.changeCount
            }
        }
    }

    private func target() throws -> NSRunningApplication {
        guard AXIsProcessTrusted() else {
            throw SpotError.failed(1, "Openspot cannot paste. Press `⌘V` to paste, or allow Openspot in Accessibility.", fix: URL(string: Self.accessibility)!)
        }
        guard let target = front?.outside else {
            throw SpotError.fault("Openspot cannot paste. Open the app to paste into, then try again.")
        }
        return target
    }

    private static func put(_ value: Pasted, marked types: Set<String>) -> ClipboardLoan? {
        let board = NSPasteboard.general
        let items = (board.pasteboardItems ?? []).map { item in
            Dictionary(item.types.compactMap { type in item.data(forType: type).map { (type.rawValue, $0) } }) { first, _ in first }
        }
        let item = NSPasteboardItem()
        switch value {
        case .text(let text): item.setString(text, forType: .string)
        case .file(let url): fill(item, with: url)
        }
        for type in types { item.setData(Data(), forType: NSPasteboard.PasteboardType(type)) }
        board.prepareForNewContents(with: .currentHostOnly)
        guard board.writeObjects([item]) else { return nil }
        return ClipboardLoan(kept: items, count: board.changeCount)
    }

    private func post(_ letter: Character, code fallback: CGKeyCode, to target: NSRunningApplication) throws {
        if NSRunningApplication.current.isActive {
            target.activate()
            for _ in 0..<Self.activationChecks where !Thread.isMainThread && !target.isActive { usleep(Self.activationPause) }
        }
        let read = { MainActor.assumeIsolated { SpotKeyLayouts.readCommandCode(of: letter) } }
        let code = (Thread.isMainThread ? read() : DispatchQueue.main.sync(execute: read)) ?? fallback
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: isDown)
            event?.flags = .maskCommand
            event?.postToPid(target.processIdentifier)
        }
    }

    static func write(_ objects: [any NSPasteboardWriting]) {
        board.withLock { _ in
            NSPasteboard.general.clearContents()
            NSPasteboard.general.writeObjects(objects)
        }
    }

    static func copy(_ url: URL, to pasteboard: NSPasteboard) -> Bool {
        let item = NSPasteboardItem()
        fill(item, with: url)
        pasteboard.clearContents()
        return pasteboard.writeObjects([item]) && pasteboard.string(forType: .fileURL) == url.absoluteString
    }

    private static func fill(_ item: NSPasteboardItem, with url: URL) {
        item.setString(url.absoluteString, forType: .fileURL)
        if let picture = NSImage(contentsOf: url)?.tiffRepresentation {
            item.setData(picture, forType: .tiff)
            if url.pathExtension.lowercased() == "png", let data = try? Data(contentsOf: url) { item.setData(data, forType: .png) }
        }
    }
}
