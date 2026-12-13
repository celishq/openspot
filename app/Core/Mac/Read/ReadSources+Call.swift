import Foundation

extension ReadSources {
    static let rule = CallRule(use: .context, used: "read what the person works on", flags: .needsApp)
    static let browserRule = CallRule(use: .context, used: rule.used, flags: rule.flags, needs: [.automation])
    static func browserAct(_ used: String) -> CallRule {
        CallRule(use: .browser, used: used, inShow: .changes("changes a browser"), flags: rule.flags, needs: [.automation])
    }

    static let selectionRule = CallRule(use: .context, used: rule.used, flags: rule.flags, mayNeed: [.accessibility, .automation])

    static func text(in context: CallContext, _ read: @escaping @Sendable (ReadSources, Bool) async throws -> String) -> CommandAPI.Work {
        let reads = context.mac.reads
        let asks = !context.isInShow
        return CommandAnswer.work {
            try await read(ReadSources(mac: try Mac.part(reads, "reads")), asks)
        }
    }

    static func work(in context: CallContext, asks: Bool? = nil, _ read: @escaping @Sendable (ReadSources, Bool) async throws -> [TextBlock]) -> CommandAPI.Work {
        let reads = context.mac.reads
        let board = context.mac.clipboard
        let runs = context.runs
        let asks = asks ?? !context.isInShow
        return CommandAnswer.work {
            var sources = ReadSources(mac: try Mac.part(reads, "reads"))
            if let board, let runs { sources.copy = { await Clipboard(board: board).selection(runs: runs) } }
            return try await read(sources, asks).map(\.text).joined(separator: "\n")
        }
    }
}
