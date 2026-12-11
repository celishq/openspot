import Foundation

public protocol MacClipboard: Sendable {
    func copy(text: String) throws
    func lend(_ value: Pasted, marked types: Set<String>) throws -> ClipboardLoan
    func end(_ loan: ClipboardLoan) -> Int?
    func copy(file: URL) throws
    func copy(picture: Data, format: PictureFormat) throws
    func text() -> String
    func types() -> Set<String>
    func files() -> [URL]
    func count() -> Int
    func image() -> Data?
    func paste() throws
    func copySelection() throws
}
