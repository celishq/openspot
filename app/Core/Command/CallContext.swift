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
    let events: KeptStore<any EventStore>
    let reminders: KeptStore<any ReminderStore>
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

    func readAuthorization() -> Authorization {
        .reading((caller.map { Set($0.authorizedHosts.keys) } ?? installedHosts()).union(places.config.read().authorizedSpotServers), as: places.account)
    }

    func readFence() -> (caller: Spot, sandbox: Sandbox)? {
        guard let caller else { return nil }
        guard var sandbox = caller.fence(in: Self.chosenSettings(of: caller.id, in: places)) else { return nil }
        sandbox.reads += request.caller?.given ?? []
        return (caller, sandbox)
    }

    static func chosenSettings(of spot: String, in places: AppPlaces) -> [String: [String: String]] {
        var chosen: [String: [String: String]] = [:]
        for setting in places.config.read().settings where setting.spot == spot { chosen[spot, default: [:]][setting.key] = setting.value }
        return chosen
    }
}
