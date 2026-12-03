import Foundation

public protocol MacClipboard: Sendable {
    func copy(text: String) throws
    func copy(secret: String) throws -> Int
    func clear(unchangedSince count: Int)
    func copy(file: URL) throws
    func text() -> String
    func types() -> Set<String>
    func files() -> [URL]
    func count() -> Int
    func image() -> Data?
    func paste() throws
    func paste(_ value: Pasted) throws -> KeptCopy
    func putBack(_ copy: KeptCopy) -> Int?
    var pastePause: Duration { get }
}
