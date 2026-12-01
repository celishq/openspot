import Foundation

public enum FileCall: NounCall {
    case open([String], reveals: Bool)

    static let noun = CommandNoun("file", group: .mac, verbs: [
        CommandVerb("open", "<path>... [--reveal]", "Opens each file in its app, or with --reveal shows them selected in Finder.", rule: CallRule(used: "opened a file", inShow: .changes("opens a file"))) { words in
            guard let fit = words.fit, !fit.rest.isEmpty else { return nil }
            return Self.open(fit.rest, reveals: fit.has("--reveal"))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .open(let paths, let reveals) = self else { return nil }
        let folder = context.folder
        let act = reveals ? context.mac.revealFiles : context.mac.openFiles
        return CommandAnswer.work {
            let files = paths.map { URL(fileURLWithPath: $0, relativeTo: folder).standardizedFileURL }
            if let missing = zip(paths, files).first(where: { !FileManager.default.fileExists(atPath: $0.1.path) }) {
                throw SpotError.fault("Openspot cannot find \(missing.0). Check the path, or copy the file again.")
            }
            let act = try Mac.part(act, "Finder")
            await act(files)
            return ""
        }
    }
}
