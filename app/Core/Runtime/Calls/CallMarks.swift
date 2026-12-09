import Foundation

public struct CallMarks: Equatable, Sendable {
    public private(set) var start: String?
    public private(set) var ends: [String] = []

    init() {}

    init(blocks: [TextBlock]) {
        if let tag = blocks.first?.fields.first, tag.key == RootKey.call.rawValue { start = tag.value }
        for block in blocks {
            guard let end = block.fields.first, end.key == RootKey.end.rawValue else { continue }
            ends.append(end.value.isEmpty ? String(CallOwner.first) : end.value)
        }
    }
}
