import Foundation

public struct DropKinds: Equatable, Sendable {
    public let extensions: Set<String>
    public let folders: Bool
    public let anyFile: Bool
    public let isDeclared: Bool
    let words: [String]

    public init(_ words: [String] = []) {
        self.words = words
        let words = Set(words.map { $0.lowercased() })
        anyFile = words.contains("*")
        folders = words.contains("folder")
        extensions = words.subtracting(["", "*", "folder"]).reduce(into: []) { endings, word in
            let named = Thing.ContentType(rawValue: word)?.endings ?? []
            endings.formUnion(named.isEmpty ? [word] : named)
        }
        isDeclared = !words.isEmpty
    }

    public var files: Bool {
        anyFile || !extensions.isEmpty
    }

    public var takesFolders: Bool {
        folders || anyFile
    }

    var takesAny: Bool {
        files || takesFolders
    }

    func takes(_ value: Thing) -> Bool {
        guard case .files(let files) = value.payload else { return false }
        return !files.paths.isEmpty && files.paths.allSatisfy { takes(path: $0, kind: files.kind(of: $0)) }
    }

    func takes(path: String, kind: FileKinds.Kind?) -> Bool {
        guard let kind else { return false }
        if kind == .folder { return takesFolders }
        return anyFile || extensions.contains(URL(fileURLWithPath: path).pathExtension.lowercased())
    }
}
