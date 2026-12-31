import Foundation

public struct FilePick: Equatable, Sendable {
    private static let app = "app"
    private static let folder = "folder"
    private static let kinds = [
        app: "com.apple.application-bundle", folder: "public.folder", "file": "public.data", "*": "public.data", "image": "public.image", "video": "public.movie", "audio": "public.audio", "text": "public.text",
    ]

    public let takes: [String]
    public let isMany: Bool

    public init(takes: [String], isMany: Bool = false) {
        self.takes = takes
        self.isMany = isMany
    }

    public var withoutFolders: FilePick {
        let files = takes.filter { $0 != Self.folder }
        return FilePick(takes: files.isEmpty ? ["*"] : files, isMany: isMany)
    }

    public var isApps: Bool {
        takes.contains(Self.app)
    }

    public var types: [String] {
        takes.compactMap { Self.kinds[$0] }
    }

    public var endings: [String] {
        takes.filter { Self.kinds[$0] == nil }
    }

    public var takesFolders: Bool {
        takes.isEmpty || takes.contains(Self.folder)
    }

    public var takesFiles: Bool {
        takes.isEmpty || takes.contains { $0 != Self.folder }
    }

    public var start: String? {
        isApps ? "/Applications" : nil
    }

    public var noun: String {
        isApps ? "App" : takesFolders && takesFiles ? "Item" : takesFolders ? "Folder" : "File"
    }

    public func isHome(_ path: String, home: String = NSHomeDirectory()) -> Bool {
        path == Sandbox.home || path == home
    }

    public func name(of path: String, home: String = NSHomeDirectory()) -> String {
        if isHome(path, home: home) { return "Home folder" }
        let last = (path as NSString).lastPathComponent
        return isApps ? (last as NSString).deletingPathExtension : last
    }
}
