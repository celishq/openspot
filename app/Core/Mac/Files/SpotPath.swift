import Foundation

struct SpotPath {
    let given: String
    let url: URL
    private let data: URL?
    private let fence: (caller: Spot, reach: SpotFence)?

    init(_ given: String, in context: CallContext) {
        let home = Self.home(of: context)
        let expanded = given == "~" ? home : given.hasPrefix("~/") ? home + given.dropFirst(1) : given
        self.init(given, expanded: expanded, from: Self.data(of: context) ?? context.folder, in: context)
    }

    init(typed given: String, in context: CallContext) {
        self.init(given, expanded: given, from: context.folder, in: context)
    }

    private init(_ given: String, expanded: String, from folder: URL, in context: CallContext) {
        self.given = given
        url = URL(fileURLWithPath: expanded, relativeTo: folder).standardizedFileURL
        data = Self.data(of: context)
        fence = context.readFence().map { ($0.caller, SpotFence($0.sandbox, of: $0.caller, in: Self.environment(of: context))) }
    }

    private static func environment(of context: CallContext) -> [String: String] {
        context.runs?.environment ?? ProcessInfo.processInfo.environment
    }

    private static func home(of context: CallContext) -> String {
        environment(of: context)["HOME"] ?? NSHomeDirectory()
    }

    private static func data(of context: CallContext) -> URL? {
        context.caller?.dataName.map { ScriptProcess.dataFolder(base: environment(of: context), dataName: $0).standardizedFileURL }
    }

    var isInData: Bool {
        data.map { url.deletingLastPathComponent().path.hasPrefix($0.path) } ?? false
    }

    var missing: String {
        "Openspot cannot find \(given). Check the path, or copy the file again."
    }

    func readable() throws -> URL {
        guard let fence, !fence.reach.allows(reading: url) else { return url }
        throw SpotError.fault("Openspot keeps \(fence.caller.name) from reading \(url.path). Add its folder to `files` in its spot.toml.")
    }

    func writable() throws -> URL {
        guard let fence else { return url }
        let climbs = given.split(separator: "/").contains("..")
        guard climbs || !fence.reach.allows(writing: url) else { return url }
        throw SpotError.fault("Openspot keeps \(fence.caller.name) from writing \(url.path). Name a file in its data folder or a temp folder, or add its folder to `files` in its spot.toml.")
    }
}
