extension Peek {
    static func actions(of blocks: [TextBlock]) -> [CommandAction] {
        let buttons = blocks.dropFirst().filter { $0.fields.first?.key == BlockKind.button.word }
        let names = buttons.compactMap { $0.fields.first?.value }
        return buttons.compactMap { block in
            guard let name = block.fields.first?.value, let title = block.value("title") else { return nil }
            switch BlockAct(block: block) {
            case .handler(let word)?: return CommandAction(id: word, title: title, scope: .item, after: .close)
            case let act?: return .act(act, name: name, title: title)
            case nil: guard block.values(BlockAct.key).isEmpty else { return nil }
            }
            if names.contains(where: { $0.hasPrefix(name + ".") }) { return .group(name, title: title) }
            return CommandAction(id: name, title: title, scope: .item, after: .close)
        }
    }
}
