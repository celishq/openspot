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
    let stdin: any ByteStream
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

    func installedHosts() -> Set<AuthorizedHost> {
        Set(((try? places.spots.scan())?.spots ?? []).flatMap(\.authorizedHosts.keys))
    }

    func unaskedHosts() -> Set<AuthorizedHost> {
        Authorization.unaskedHosts(of: caller, installed: caller == nil ? installedHosts() : []).union(places.config.read().signedServers.compactMap(AuthorizedHost.init(text:)))
    }

    func readFence() -> (caller: Spot, sandbox: Sandbox)? {
        guard let caller else { return nil }
        return (caller, Sandbox(uses: caller.uses, folders: caller.writes(in: Self.chosenSettings(of: caller.id, in: places))))
    }

    static func chosenSettings(of spot: String, in places: AppPlaces) -> [String: [String: String]] {
        var chosen: [String: [String: String]] = [:]
        for setting in places.config.read().settings where setting.spot == spot { chosen[spot, default: [:]][setting.key] = setting.value }
        return chosen
    }
}
