import Foundation

public struct FilePick: Equatable, Sendable {
    private static let app = "app"

    public let takes: [String]

    public var isApps: Bool {
        takes.contains(Self.app)
    }

    public var types: [String] {
        isApps ? ["com.apple.application-bundle"] : []
    }

    public var endings: [String] {
        takes.filter { $0 != Self.app }
    }

    public var start: String? {
        isApps ? "/Applications" : nil
    }

    public var noun: String {
        isApps ? "App" : "Folder"
    }

    public func name(of path: String) -> String {
        let last = (path as NSString).lastPathComponent
        return isApps ? (last as NSString).deletingPathExtension : last
    }
}
