import Foundation

public enum FileIcon: Hashable, Sendable {
    case file(String)
    case type(String)

    private static let ownIconExtensions: Set<String> = ["app", "appex", "prefpane"]

    public init(path: String) {
        let path = (path as NSString).expandingTildeInPath
        let suffix = (path as NSString).pathExtension.lowercased()
        self = suffix.isEmpty || Self.ownIconExtensions.contains(suffix) ? .file(path) : .type(suffix)
    }
}
