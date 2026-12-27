import Foundation

public indirect enum BlockAct: Equatable, Sendable {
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

    var needsPanel: Bool {
        guard case .commands(let lines) = self else { return false }
        return lines.contains { $0.verb?.verb.rule.flags.contains(.needsPanel) == true }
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
}
