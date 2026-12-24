import Foundation

public struct FilePick: Equatable, Sendable {
    private static let app = "app"
    private static let folder = "folder"
    private static let kinds = [
        app: "com.apple.application-bundle", "file": "public.data", "image": "public.image", "video": "public.movie", "audio": "public.audio", "text": "public.text",
    ]

    public let takes: [String]

    public var isApps: Bool {
        takes.contains(Self.app)
    }

    public var types: [String] {
        takes.compactMap { Self.kinds[$0] }
    }

    public var endings: [String] {
        takes.filter { $0 != Self.folder && Self.kinds[$0] == nil }
    }

    public var start: String? {
        isApps ? "/Applications" : nil
    }

    public var noun: String {
        isApps ? "App" : types.isEmpty && endings.isEmpty ? "Folder" : "File"
    }

    public func name(of path: String) -> String {
        let last = (path as NSString).lastPathComponent
        return isApps ? (last as NSString).deletingPathExtension : last
    }
}
