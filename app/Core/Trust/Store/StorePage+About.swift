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

    public var facts: [ManageFact] {
        var facts = [ManageFact(name: "Author", value: authors.first?.name ?? "No one")]
        if let version { facts.append(ManageFact(name: "Version", value: version)) }
        facts.append(ManageFact(name: "Size", value: samples.size.name.capitalized))
        if let updated { facts.append(ManageFact(name: "Updated", value: updated.hasPrefix("Updated ") ? String(updated.dropFirst("Updated ".count)) : updated)) }
        facts.append(ManageFact(name: "Signature", value: button == .edited ? "Edited, updates paused" : signer.map { "Signed by \($0)" } ?? "Unsigned"))
        return facts
    }
}
