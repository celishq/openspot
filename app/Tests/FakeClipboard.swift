import Foundation
@testable import OpenspotCore

final class FakeClipboard: MacClipboard, MacEvents, @unchecked Sendable {
    private let lock = NSLock()
    private var textValue: String
    private var typesValue: Set<String> = [ClipboardContents.textType]
    private var filesValue: [URL] = []
    private var imageValue = Data()
    private var countValue = 0
    private var readsValue = 0
    private var pasteValue = 0
    private var lentValue: [String] = []
    private var staysHereValue = false
    private var frontValue: FrontApp?
    private var selectionValue: String?
    private var copiesValue = 0

    init(text: String = "") {
        textValue = text
    }

    func copy(_ text: String) {
        lock.withLock {
            textValue = text
            typesValue = [ClipboardContents.textType]
            filesValue = []
            staysHereValue = false
            countValue += 1
        }
    }

    func copy(files: [URL]) {
        lock.withLock {
            typesValue = ["public.file-url", ClipboardContents.textType]
            filesValue = files
            countValue += 1
        }
    }

    func copy(image: Data, kind: String) {
        lock.withLock {
            imageValue = image
            typesValue = [kind == "png" ? ClipboardContents.pngType : ClipboardContents.tiffType]
            filesValue = []
            countValue += 1
        }
    }

    func copy(_ text: String, marked types: Set<String>) {
        lock.withLock {
            textValue = text
            typesValue = types.union([ClipboardContents.textType])
            filesValue = []
            countValue += 1
        }
    }

    func copy(concealed text: String) {
        lock.withLock {
            textValue = text
            typesValue = [ClipboardContents.concealedType, ClipboardContents.textType]
            filesValue = []
            countValue += 1
        }
    }

    func copy(text: String) throws { copy(text) }
    func copy(picture: Data, format: PictureFormat) throws {
        lock.withLock {
            imageValue = picture
            typesValue = [format.rawValue]
            filesValue = []
            countValue += 1
        }
    }
    var staysHere: Bool { lock.withLock { staysHereValue } }
    func copy(file: URL) throws { copy(file.absoluteString) }
    func text() -> String {
        lock.withLock {
            readsValue += 1
            return textValue
        }
    }
    var textReads: Int { lock.withLock { readsValue } }
    func types() -> Set<String> { lock.withLock { typesValue } }
    func files() -> [URL] { lock.withLock { filesValue } }
    func count() -> Int { lock.withLock { countValue } }
    func picture() -> Data { lock.withLock { imageValue } }
    func image() -> Data? {
        lock.withLock {
            guard typesValue.contains(ClipboardContents.pngType) || typesValue.contains(ClipboardContents.tiffType) else { return nil }
            return imageValue
        }
    }
    func paste() throws { lock.withLock { pasteValue += 1 } }
    func copySelection() throws {
        let selection = lock.withLock {
            copiesValue += 1
            return selectionValue
        }
        if let selection { copy(selection) }
    }
    var selection: String? {
        get { lock.withLock { selectionValue } }
        set { lock.withLock { selectionValue = newValue } }
    }
    var copies: Int { lock.withLock { copiesValue } }
    func lend(_ value: Pasted, marked types: Set<String>) throws -> ClipboardLoan {
        lock.withLock {
            let kept = [["text": Data(textValue.utf8), "types": Data(typesValue.sorted().joined(separator: "\n").utf8)]] + filesValue.map { ["file": Data($0.absoluteString.utf8)] }
            switch value {
            case .text(let text): textValue = text
            case .file(let url): textValue = url.absoluteString
            }
            typesValue = types.union([ClipboardContents.textType])
            filesValue = []
            staysHereValue = true
            countValue += 1
            lentValue.append(textValue)
            return ClipboardLoan(kept: kept, count: countValue)
        }
    }
    func end(_ loan: ClipboardLoan) -> Int? {
        lock.withLock {
            guard countValue == loan.count else { return nil }
            textValue = loan.kept.compactMap { $0["text"] }.first.map { String(decoding: $0, as: UTF8.self) } ?? ""
            filesValue = loan.kept.compactMap { $0["file"] }.compactMap { URL(string: String(decoding: $0, as: UTF8.self)) }
            typesValue = Set(loan.kept.compactMap { $0["types"] }.first.map { String(decoding: $0, as: UTF8.self).split(separator: "\n").map(String.init) } ?? [])
            staysHereValue = false
            countValue += 1
            return countValue
        }
    }
    var lent: [String] { lock.withLock { lentValue } }
    var front: FrontApp? {
        get { lock.withLock { frontValue } }
        set { lock.withLock { frontValue = newValue } }
    }

    func listen(_ heard: @escaping @MainActor (AppSignal) -> Void) {}
    var clipboardCount: Int { lock.withLock { countValue } }
    var frontApp: FrontApp? { front }
    var idleSeconds: TimeInterval { 0 }
    var pasteCount: Int { lock.withLock { pasteValue } }
    func measureLoad() -> LoadSample { LoadSample(busy: 0, total: 0, memory: 0) }
}
