import Foundation

extension Mac {
    var sources: ReadSources? {
        reads.flatMap { reads in apps.map { ReadSources(mac: reads, apps: $0) } }
    }
}

extension ReadSources {
    static let rule = CallRule(use: .context, used: "read what the person works on", flags: .needsApp)
    static let browserRule = CallRule(use: .context, used: rule.used, flags: rule.flags, needs: [.automation])
    static func browserAct(_ used: String) -> CallRule {
        CallRule(use: .open, used: used, inShow: .changes("changes a browser"), flags: rule.flags, needs: [.automation])
    }

    static let closeRule = CallRule(use: .apps, used: "closed a tab", inShow: .changes("changes a browser"), flags: rule.flags, mayNeed: [.automation])
    static let selectionRule = CallRule(use: .context, used: rule.used, flags: rule.flags, mayNeed: [.accessibility, .automation])

    static func text(in context: CallContext, _ read: @escaping @Sendable (ReadSources, Bool) async throws -> String) -> CommandAPI.Work {
        let mac = context.mac
        let asks = !context.isInShow
        return CommandAnswer.work {
            try await read(try Mac.part(mac.sources, "reads"), asks)
        }
    }

    static func work(in context: CallContext, asks: Bool? = nil, _ read: @escaping @Sendable (ReadSources, Bool) async throws -> [TextBlock]) -> CommandAPI.Work {
        let mac = context.mac
        let board = context.mac.clipboard
        let runs = context.runs
        let asks = asks ?? !context.isInShow
        return CommandAnswer.work {
            var sources = try Mac.part(mac.sources, "reads")
            if let board, let runs { sources.copy = { await Clipboard(board: board).selection(loans: runs.clipboardLoans, clock: runs.clock) } }
            return try await read(sources, asks).map(\.text).joined(separator: "\n")
        }
    }
}
