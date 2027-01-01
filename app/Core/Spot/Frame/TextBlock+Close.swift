extension TextBlock {
    func staying(by actions: Set<String>) -> TextBlock {
        guard BlockKind.button.holds(self), value(ItemKey.close) == nil, let id = value(BlockKind.button.word) else { return self }
        let called: String? = switch BlockAct(block: self) {
        case .handler(let word)?: word
        case nil: id
        default: nil
        }
        guard let called, actions.contains(called) else { return self }
        return TextBlock(fields: fields + [Field(key: ItemKey.close.rawValue, value: "false")], firstLine: firstLine, children: children)
    }
}
