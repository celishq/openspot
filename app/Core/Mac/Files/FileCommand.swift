import Foundation

public enum FileCommand: NounCommand {
    case open([String], reveals: Bool)
    case read(String)
    case write(String)
    case remove(String, force: Bool)

    static let noun = CommandNoun("file", group: .mac, verbs: [
        CommandVerb("open", "<path>... [--reveal]", "Opens each file in its app, or with --reveal shows them selected in Finder. A relative path is in the spot's data folder.", rule: CallRule(used: "opened a file", inShow: .changes("opens a file"))) { words in
            guard let fit = words.fit, !fit.rest.isEmpty else { return nil }
            return Self.open(fit.rest, reveals: fit.has("--reveal"))
        },
        CommandVerb("read", "<path>", "Prints the text of the file. A relative path is in the spot's data folder.") { $0.one.map(Self.read) },
        CommandVerb("write", "<path>", "Writes stdin as the whole file. A relative path is in the spot's data folder, which it makes. Elsewhere the folder must be there, and a spot writes outside its data folder and temp folders only to a folder in its `files`.", rule: CallRule(used: "wrote a file", inShow: .changes("writes a file"), flags: .readsInput)) { $0.one.map(Self.write) },
        CommandVerb("remove", "<path> [--force]", "Moves the file to the Trash, or with --force deletes it for good. A relative path is in the spot's data folder, and a spot removes a file outside its data folder and temp folders only from a folder in its `files`.", rule: CallRule(used: "removed a file", inShow: .changes("removes a file"))) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.remove(fit.rest[0], force: fit.has("--force"))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .open(let paths, let reveals):
            let act = reveals ? context.mac.revealFiles : context.mac.openFiles
            let files = paths.map { SpotPath($0, in: context) }
            return CommandAnswer.work {
                if let missing = files.first(where: { !FileManager.default.fileExists(atPath: $0.url.path) }) { throw SpotError.fault(missing.missing) }
                let act = try Mac.part(act, "Finder")
                await act(files.map(\.url))
                return ""
            }
        case .read(let path):
            let file = SpotPath(path, in: context)
            return CommandAnswer.work {
                guard let data = FileManager.default.contents(atPath: file.url.path) else { throw SpotError.fault(file.missing) }
                return String(decoding: data, as: UTF8.self)
            }
        case .write(let path):
            let file = SpotPath(path, in: context)
            if let refusal = file.refusal(in: context) { return refusal }
            let input = context.input
            return CommandAnswer.work {
                let text = await input()
                let place = file.url.deletingLastPathComponent()
                if file.isInData {
                    try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
                } else if !FileManager.default.fileExists(atPath: place.path) {
                    throw SpotError.fault("Openspot cannot find \(place.path). Check the path, or copy the file again.")
                }
                try Data(text.utf8).write(to: file.url, options: .atomic)
                return ""
            }
        case .remove(let path, let force):
            let file = SpotPath(path, in: context)
            if let refusal = file.refusal(in: context) { return refusal }
            let trash = context.trash
            return CommandAnswer.work {
                var folder: ObjCBool = false
                guard FileManager.default.fileExists(atPath: file.url.path, isDirectory: &folder) else { throw SpotError.fault(file.missing) }
                guard !folder.boolValue else { throw SpotError.fault("Openspot removes only a file, and \(file.url.path) is a folder. Name a file in it.") }
                if force { try FileManager.default.removeItem(at: file.url) } else { try trash(file.url) }
                return ""
            }
        }
    }
}
