import Foundation

public struct PeekAct: Equatable, Sendable {
    static let key = "action"

    let lines: [ActionLine]

    init?(block: TextBlock) {
        let texts = block.values(Self.key)
        let lines = texts.compactMap(ActionLine.init(text:))
        guard !lines.isEmpty, lines.count == texts.count else { return nil }
        self.lines = lines
    }

    public var word: String? {
        guard lines.count == 1, let line = lines.first, line.words.count == 1 else { return nil }
        return line.words.first
    }

    func failure(on api: CommandAPI, by caller: SpotCaller) async -> String? {
        for line in lines {
            let request = CommandRequest(arguments: line.words, folder: "/", caller: caller)
            guard let work = api.work(for: request, input: { "" }) else { return "Openspot has no command `openspot \(line.words.joined(separator: " "))`." }
            let answer = await work()
            guard answer.code == 0 else { return answer.errors.trimmingCharacters(in: .whitespacesAndNewlines) }
        }
        return nil
    }

    static func actions(of blocks: [TextBlock]) -> [CommandAction] {
        let buttons = blocks.dropFirst().filter { $0.fields.first?.key == BlockKind.button.word }
        let names = buttons.compactMap { $0.fields.first?.value }
        return buttons.compactMap { block in
            guard let name = block.fields.first?.value, let title = block.value("title") else { return nil }
            if let word = PeekAct(block: block)?.word { return CommandAction(id: word, title: title, scope: .item, after: .close) }
            if let act = PeekAct(block: block) { return .act(act, name: name, title: title) }
            guard block.values(key).isEmpty else { return nil }
            if names.contains(where: { $0.hasPrefix(name + ".") }) { return .group(name, title: title) }
            return CommandAction(id: name, title: title, scope: .item, after: .close)
        }
    }
}
