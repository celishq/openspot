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

    public var information: SpotInformation {
        SpotInformation(
            author: authors.first?.name, version: version, updated: updated.map { $0.hasPrefix("Updated ") ? String($0.dropFirst("Updated ".count)) : $0 },
            signer: signer, isEdited: button == .edited
        )
    }

    public var facts: [ManageFact] {
        information.facts
    }

    public var signedLine: String {
        information.signedLine
    }
}
