import Foundation

struct CallContext {
    let mac: Mac
    let api: CommandAPI
    let request: CommandRequest
    let places: AppPlaces
    let app: (any RunningApp)?
    let runs: SpotRuns?
    let account: Account?
    let secrets: SecretStore
    let trash: @Sendable (URL) throws -> Void
    let raise: (@Sendable (AppSignal) async -> Void)?
    let caller: Spot?
    let spot: String?
    let isInShow: Bool
    let input: @Sendable () async -> String
    let output: CommandOutput
    let calendar: CalendarCalls
    let reminders: RemindersCalls
    let nouns: [CommandNoun]

    var usage: String {
        CommandLineCall.usage(of: nouns)
    }

    var folder: URL {
        request.place
    }

    var channel: Spot? {
        request.isFromGroup ? nil : caller
    }

    func readFence() -> (caller: Spot, sandbox: Sandbox)? {
        guard let caller, !caller.uses.contains(.files) else { return nil }
        var chosen: [String: [String: String]] = [:]
        for setting in places.config.read().settings where setting.spot == caller.id { chosen[caller.id, default: [:]][setting.key] = setting.value }
        return (caller, Sandbox(uses: caller.uses, folders: caller.writes(in: chosen)))
    }
}
