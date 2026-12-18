import Foundation

struct SpotPath {
    let given: String
    let url: URL
    let data: URL?

    init(_ given: String, in context: CallContext) {
        let own = context.runs?.environment ?? ProcessInfo.processInfo.environment
        let home = own["HOME"] ?? NSHomeDirectory()
        let expanded = given == "~" ? home : given.hasPrefix("~/") ? home + given.dropFirst(1) : given
        self.given = given
        data = context.caller?.dataName.map { ScriptProcess.dataFolder(base: own, dataName: $0).standardizedFileURL }
        url = URL(fileURLWithPath: expanded, relativeTo: data ?? context.folder).standardizedFileURL
    }

    var isInData: Bool {
        data.map { url.deletingLastPathComponent().path.hasPrefix($0.path) } ?? false
    }

    var missing: String {
        "Openspot cannot find \(given). Check the path, or copy the file again."
    }

    func readRefusal(in context: CallContext) -> CommandAPI.Work? {
        guard let fence = context.readFence(), !SpotUse.runsOutsideTheSandbox(fence.caller.uses) else { return nil }
        let own = context.runs?.environment ?? ProcessInfo.processInfo.environment
        let temp = fence.caller.dataName.map { ScriptProcess.tempFolder(base: own, dataName: $0).path } ?? own["TMPDIR"] ?? NSTemporaryDirectory()
        guard !fence.sandbox.allows(reading: url, data: data?.path, temp: temp, home: own["HOME"] ?? NSHomeDirectory()) else { return nil }
        let line = "Openspot keeps \(fence.caller.name) from reading \(url.path). Add its folder to `files` in its spot.toml.\n"
        return { CommandAnswer(errors: line, code: 1) }
    }

    func refusal(in context: CallContext) -> CommandAPI.Work? {
        guard let fence = context.readFence() else { return nil }
        let own = ProcessInfo.processInfo.environment
        let climbs = given.split(separator: "/").contains("..")
        guard climbs || !fence.sandbox.allows(writing: url, data: data?.path, temp: own["TMPDIR"] ?? NSTemporaryDirectory(), home: own["HOME"] ?? NSHomeDirectory()) else { return nil }
        let line = "Openspot keeps \(fence.caller.name) from writing \(url.path). Name a file in its data folder or a temp folder, or add its folder to `files` in its spot.toml.\n"
        return { CommandAnswer(errors: line, code: 1) }
    }
}
