import Foundation

struct ThemeFile: Sendable {
    private static let lock = NSLock()

    let url: URL

    func change(_ work: (inout ConfigDocument) -> Void) throws {
        try Self.lock.withLock {
            var document = try ConfigDocument(text: (try? String(contentsOf: url, encoding: .utf8)) ?? "")
            work(&document)
            try document.text.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
