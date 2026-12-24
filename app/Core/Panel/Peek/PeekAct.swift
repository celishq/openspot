import Foundation

public indirect enum PeekAct: Equatable, Sendable {
    case handler(String)
    case commands([ActionLine])

    static let key = "action"

    init?(block: TextBlock) {
        let texts = block.values(Self.key)
        let lines = texts.compactMap(ActionLine.init(text:))
        guard !lines.isEmpty, lines.count == texts.count else { return nil }
        if lines.count == 1, let words = lines.first?.words, words.count == 1 { self = .handler(words[0]) } else { self = .commands(lines) }
    }

    public var word: String? {
        if case .handler(let word) = self { word } else { nil }
    }

    private static let panelCommands = [["route"], ["session"], ["panel"], ["spot", "open"], ["spot", "push"], ["spot", "edit"], ["store", "open"], ["app", "settings"]]

    var movesPanel: Bool {
        guard case .commands(let lines) = self else { return false }
        return lines.contains { line in Self.panelCommands.contains { line.words.starts(with: $0) } }
    }

    @MainActor
    func perform(on api: CommandAPI?, by spot: Spot, failing: @escaping @MainActor (String) -> Void) {
        guard case .commands(let lines) = self, let api else { return }
        let caller = SpotCaller(spot: spot)
        Task {
            if let failure = await Self.failure(of: lines, on: api, by: caller) { failing(failure) }
        }
    }

    private static func failure(of lines: [ActionLine], on api: CommandAPI, by caller: SpotCaller) async -> String? {
        for line in lines {
            let request = CommandRequest(arguments: line.words, folder: "/", caller: caller)
            guard let work = api.work(for: request) else { return "Openspot has no command `openspot \(line.words.joined(separator: " "))`." }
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
            switch PeekAct(block: block) {
            case .handler(let word)?: return CommandAction(id: word, title: title, scope: .item, after: .close)
            case let act?: return .act(act, name: name, title: title)
            case nil: guard block.values(key).isEmpty else { return nil }
            }
            if names.contains(where: { $0.hasPrefix(name + ".") }) { return .group(name, title: title) }
            return CommandAction(id: name, title: title, scope: .item, after: .close)
        }
    }
}
