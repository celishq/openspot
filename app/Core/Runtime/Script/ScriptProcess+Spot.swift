import Foundation

extension ScriptProcess {
    static let appVariables: Set<String> = ["OPENSPOT_EDIT", "OPENSPOT_EDIT_FILE", "OPENSPOT_EDIT_FAILURE", "OPENSPOT_CONFIG", "OPENSPOT_SPOTS"]

    convenience init(spot: Spot, sending message: Message?, limit: TimeInterval?, until span: RunLimit.Span = .firstFrame, stopPause: TimeInterval = 2, variables: [String: String] = [:], settings: [String: [String: String]] = [:], errorLimit: Int? = 64 * 1024, base: [String: String]?, folder: URL? = nil, clock: RunClock = RunClock()) {
        self.init(
            url: spot.url, name: spot.url.path, arguments: message.map { [$0.handler] } ?? [], mode: message.map { .once(input: $0.text) } ?? .stays,
            limit: limit, until: span, stopPause: stopPause, dataName: spot.dataName, variables: variables.merging([CallWords.spotVariable: spot.id]) { given, _ in given },
            withheld: spot.isBuiltIn ? [] : Self.appVariables,
            errorLimit: errorLimit, sandbox: spot.fence(in: settings, given: message), base: base, folder: folder, clock: clock
        )
    }
}
