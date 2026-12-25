import Foundation

enum FileCall: NounCall {
    case open(OpenFilesCall)
    case read(String)
    case write(String)
    case remove(String, force: Bool)

    private static let unreadable: Int32 = 6

    static let noun = CommandNoun("file", verbs: [
        CommandVerb("open", OpenFilesCall.form, rule: OpenFilesCall.rule) { OpenFilesCall($0).map(Self.open) },
        CommandVerb("read", "<path>") { $0.one.map(Self.read) },
        CommandVerb("write", "<path>", rule: CallRule(used: "wrote a file", inShow: .changes("writes a file"), flags: .readsInput)) { $0.one.map(Self.write) },
        CommandVerb("remove", "<path> [--force]", rule: CallRule(used: "removed a file", inShow: .changes("removes a file"))) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.remove(fit.rest[0], force: fit.has("--force"))
        }
    ])

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        if case .open(let call) = self { call.rule(rule, spot: spot) } else { rule }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .open(let call):
            return call.work(in: context)
        case .read(let path):
            let file = SpotPath(path, in: context)
            return {
                do {
                    return CommandAnswer(output: String(decoding: try Data(contentsOf: file.readable()), as: UTF8.self))
                } catch CocoaError.fileReadNoSuchFile {
                    return CommandAnswer(failure: SpotError.fault(file.missing))
                } catch let refusal as SpotError {
                    return CommandAnswer(failure: refusal, code: Self.unreadable)
                } catch {
                    return CommandAnswer(failure: SpotError.fault("Openspot cannot read \(file.given). \(error.localizedDescription)"), code: Self.unreadable)
                }
            }
        case .write(let path):
            let file = SpotPath(path, in: context)
            let stdin = context.stdin
            return CommandAnswer.work {
                let url = try file.writable()
                let text = await stdin.text()
                let place = url.deletingLastPathComponent()
                if file.isInData {
                    try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
                } else if !FileManager.default.fileExists(atPath: place.path) {
                    throw SpotError.fault("Openspot cannot find \(place.path). Check the path, or copy the file again.")
                }
                try Data(text.utf8).write(to: url, options: .atomic)
                return ""
            }
        case .remove(let path, let force):
            let file = SpotPath(path, in: context)
            let trash = context.trash
            return CommandAnswer.work {
                let url = try file.writable()
                var folder: ObjCBool = false
                guard FileManager.default.fileExists(atPath: url.path, isDirectory: &folder) else { throw SpotError.fault(file.missing) }
                guard !folder.boolValue else { throw SpotError.fault("Openspot removes only a file, and \(url.path) is a folder. Name a file in it.") }
                if force { try FileManager.default.removeItem(at: url) } else { try trash(url) }
                return ""
            }
        }
    }
}
