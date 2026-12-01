import Foundation

public enum FileCall: NounCall {
    case open([String], reveals: Bool)
    case read(String)
    case write(String)
    case remove(String, force: Bool)

    static let noun = CommandNoun("file", group: .mac, verbs: [
        CommandVerb("open", "<path>... [--reveal]", "Opens each file in its app, or with --reveal shows them selected in Finder.", rule: CallRule(used: "opened a file", inShow: .changes("opens a file"))) { words in
            guard let fit = words.fit, !fit.rest.isEmpty else { return nil }
            return Self.open(fit.rest, reveals: fit.has("--reveal"))
        },
        CommandVerb("read", "<path>", "Prints the text of the file. A relative path is in the spot's data folder.") { $0.one.map(Self.read) },
        CommandVerb("write", "<path>", "Writes stdin as the whole file. A relative path is in the spot's data folder, which it makes. Elsewhere the folder must be there, and a spot writes outside its data folder and temp folders only with `files` in its uses.", rule: CallRule(used: "wrote a file", inShow: .changes("writes a file"), flags: .readsInput)) { $0.one.map(Self.write) },
        CommandVerb("remove", "<path> [--force]", "Moves the file to the Trash, or with --force deletes it for good. A relative path is in the spot's data folder, and a spot removes a file outside its data folder and temp folders only with `files` in its uses.", rule: CallRule(used: "removed a file", inShow: .changes("removes a file"))) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.remove(fit.rest[0], force: fit.has("--force"))
        }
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
            let file = Self.file(path, in: context)
            return CommandAnswer.work {
                guard let data = FileManager.default.contents(atPath: file.path) else { throw SpotError.fault(Self.missing(path)) }
                return String(decoding: data, as: UTF8.self)
            }
        case .write(let path):
            let file = Self.file(path, in: context)
            if let refusal = Self.refusal(of: file, path: path, in: context) { return refusal }
            let input = context.input
            let data = Self.data(of: context)
            return CommandAnswer.work {
                let text = await input()
                let place = file.deletingLastPathComponent()
                if let data, place.path.hasPrefix(data.path) {
                    try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
                } else if !FileManager.default.fileExists(atPath: place.path) {
                    throw SpotError.fault(Self.missing(place.path))
                }
                try Data(text.utf8).write(to: file, options: .atomic)
                return ""
            }
        case .remove(let path, let force):
            let file = Self.file(path, in: context)
            if let refusal = Self.refusal(of: file, path: path, in: context) { return refusal }
            let trash = context.places.trash
            return CommandAnswer.work {
                var folder: ObjCBool = false
                guard FileManager.default.fileExists(atPath: file.path, isDirectory: &folder) else { throw SpotError.fault(Self.missing(path)) }
                guard !folder.boolValue else { throw SpotError.fault("Openspot removes only a file, and \(file.path) is a folder. Name a file in it.") }
                if force { try FileManager.default.removeItem(at: file) } else { try trash(file) }
                return ""
            }
        }
    }

    private static func data(of context: CallContext) -> URL? {
        context.caller?.dataName.map { ScriptProcess.dataFolder(base: ProcessInfo.processInfo.environment, dataName: $0).standardizedFileURL }
    }

    private static func file(_ path: String, in context: CallContext) -> URL {
        let home = ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory()
        let expanded = path == "~" ? home : path.hasPrefix("~/") ? home + path.dropFirst(1) : path
        return URL(fileURLWithPath: expanded, relativeTo: data(of: context) ?? context.folder).standardizedFileURL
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
