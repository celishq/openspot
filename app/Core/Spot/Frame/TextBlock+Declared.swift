extension TextBlock {
    func taking(from actions: [Manifest.Action]) -> TextBlock {
        guard BlockKind.button.holds(self), let id = value(BlockKind.button.word) else { return self }
        let called: String? = switch BlockAct(block: self) {
        case .handler(let word)?: word
        case nil: id
        default: nil
        }
        guard let action = actions.first(where: { $0.id == called }) else { return self }
        let declared = [
            action.after == .stay ? Field(key: ItemKey.close.rawValue, value: "false") : nil,
            action.confirm.map { Field(key: "confirm", value: $0) },
        ].compactMap(\.self).filter { value($0.key) == nil }
        return declared.isEmpty ? self : TextBlock(fields: fields + declared, firstLine: firstLine, children: children)
    }
}
