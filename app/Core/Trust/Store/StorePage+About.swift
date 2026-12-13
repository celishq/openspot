import Foundation

extension StorePage {
    public var summary: String? {
        for block in shown {
            guard case .text(let paragraphs) = block, let paragraph = paragraphs.first(where: { $0.level == nil }) else { continue }
            return String(paragraph.text.characters)
        }
        return spot.subtitle
    }

    public var version: String? {
        releases.map(\.version).max().map { String($0) }
    }
}
