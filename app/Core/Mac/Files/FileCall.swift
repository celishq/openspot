import Foundation

public enum FileCall: NounCall {
    case open([String], reveals: Bool)
    case read(String)
    case write(String)
    case remove(String, force: Bool)

    static let noun = CommandNoun("file", verbs: [
        CommandVerb("open", "<path>... [--reveal]", rule: CallRule(used: "opened a file", inShow: .changes("opens a file"))) { words in
            guard let fit = words.fit, !fit.rest.isEmpty else { return nil }
            return Self.open(fit.rest, reveals: fit.has("--reveal"))
        },
        CommandVerb("read", "<path>") { $0.one.map(Self.read) },
        CommandVerb("write", "<path>", rule: CallRule(used: "wrote a file", inShow: .changes("writes a file"), flags: .readsInput)) { $0.one.map(Self.write) },
        CommandVerb("remove", "<path> [--force]", rule: CallRule(used: "removed a file", inShow: .changes("removes a file"))) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.remove(fit.rest[0], force: fit.has("--force"))
        }
    ])

    private static func pane(_ path: String) -> URL? {
        path.hasPrefix("x-apple.systempreferences:") ? URL(string: path) : nil
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .open(let paths, let reveals):
            let act = reveals ? context.mac.revealFiles : context.mac.openFiles
            let panes = paths.compactMap(Self.pane)
            let files = paths.filter { Self.pane($0) == nil }.map { SpotPath($0, in: context) }
            return CommandAnswer.work {
                if let missing = files.first(where: { !FileManager.default.fileExists(atPath: $0.url.path) }) { throw SpotError.fault(missing.missing) }
                let act = try Mac.part(act, "Finder")
                await act(panes + files.map(\.url))
                return ""
            }
        case .read(let path):
            let file = SpotPath(path, in: context)
            if let refusal = file.readRefusal(in: context) { return refusal }
            return CommandAnswer.work {
                guard let data = FileManager.default.contents(atPath: file.url.path) else { throw SpotError.fault(file.missing) }
                return String(decoding: data, as: UTF8.self)
            }
        case .write(let path):
            let file = SpotPath(path, in: context)
            if let refusal = file.refusal(in: context) { return refusal }
            let stdin = context.stdin
            return CommandAnswer.work {
                let text = await stdin.text()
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
