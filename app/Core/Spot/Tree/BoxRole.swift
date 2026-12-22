enum BoxRole: String, CaseIterable {
    case list, peek, stack, guide

    static let key = "role"

    init?(of block: TextBlock) {
        guard let role = block.value(Self.key).flatMap(BoxRole.init(rawValue:)) else { return nil }
        self = role
    }

    func box(_ id: String, _ fields: [(String, String)] = []) -> TextBlock {
        TextBlock(BlockKind.box.word, id, [(Self.key, rawValue)] + fields)
    }

    static func faults(in block: TextBlock) -> [String] {
        guard let role = block.value(key), BoxRole(rawValue: role) == nil else { return [] }
        let roles = allCases.map(\.rawValue)
        let known = roles.dropLast().joined(separator: ", ") + " or " + (roles.last ?? "")
        return ["the box \(block.value(BlockKind.box.word) ?? "") has an unknown role: \(role). Use \(known)"]
    }
}
