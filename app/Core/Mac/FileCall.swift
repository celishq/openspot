import Foundation

public enum FileCall: NounCall {
    case open([String], reveals: Bool)
    case read(String)
    case write(String)

    static let noun = CommandNoun("file", group: .mac, verbs: [
        CommandVerb("open", "<path>... [--reveal]", "Opens each file in its app, or with --reveal shows them selected in Finder.", rule: CallRule(used: "opened a file", inShow: .changes("opens a file"))) { words in
            guard let fit = words.fit, !fit.rest.isEmpty else { return nil }
            return Self.open(fit.rest, reveals: fit.has("--reveal"))
        },
        CommandVerb("read", "<path>", "Prints the text of the file.") { $0.one.map(Self.read) },
        CommandVerb("write", "<path>", "Writes stdin as the whole file, and makes its folder. A spot writes outside its data folder and temp folders only with `files` in its uses.", rule: CallRule(used: "wrote a file", inShow: .changes("writes a file"), flags: .readsInput)) { $0.one.map(Self.write) }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let folder = context.folder
        switch self {
        case .open(let paths, let reveals):
            let act = reveals ? context.mac.revealFiles : context.mac.openFiles
            return CommandAnswer.work {
                let files = paths.map { URL(fileURLWithPath: $0, relativeTo: folder).standardizedFileURL }
                if let missing = zip(paths, files).first(where: { !FileManager.default.fileExists(atPath: $0.1.path) }) {
                    throw SpotError.fault(Self.missing(missing.0))
                }
                let act = try Mac.part(act, "Finder")
                await act(files)
                return ""
            }
        case .read(let path):
            let file = URL(fileURLWithPath: path, relativeTo: folder).standardizedFileURL
            return CommandAnswer.work {
                guard let data = FileManager.default.contents(atPath: file.path) else { throw SpotError.fault(Self.missing(path)) }
                return String(decoding: data, as: UTF8.self)
            }
        case .write(let path):
            let file = URL(fileURLWithPath: path, relativeTo: folder).standardizedFileURL
            if let refusal = Self.refusal(of: file, path: path, in: context) { return refusal }
            let input = context.input
            return CommandAnswer.work {
                let text = await input()
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(text.utf8).write(to: file, options: .atomic)
                return ""
            }
        }
    }

    private static func missing(_ path: String) -> String {
        "Openspot cannot find \(path). Check the path, or copy the file again."
    }

    private static func refusal(of file: URL, path: String, in context: CallContext) -> CommandAPI.Work? {
        guard let fence = context.fence else { return nil }
        let own = ProcessInfo.processInfo.environment
        let data = fence.caller.dataName.map { ScriptProcess.dataFolder(base: own, dataName: $0).path }
        let climbs = path.split(separator: "/").contains("..")
        guard climbs || !fence.sandbox.allows(writing: file, data: data, temp: own["TMPDIR"] ?? NSTemporaryDirectory(), home: own["HOME"] ?? NSHomeDirectory()) else { return nil }
        let line = "Openspot keeps \(fence.caller.name) from writing \(file.path). Name a file in its data folder or a temp folder, or add `files` to `uses` in its spot.toml.\n"
        return { CommandAnswer(errors: line, code: 1) }
    }
}
