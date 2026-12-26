import Foundation

public struct SpotsWatchPaths: Sendable {
    public let roots: [String]
    private let folder: SpotsFolder
    private let config: String

    public init(folder: URL, config: URL) {
        let spots = Self.real(folder.path)
        self.folder = SpotsFolder(url: URL(fileURLWithPath: spots, isDirectory: true))
        self.config = Self.real(config.path)
        let configFolder = (self.config as NSString).deletingLastPathComponent
        roots = configFolder == spots ? [spots] : [spots, configFolder]
    }

    public func reports(_ path: String) -> Bool {
        path == config || folder.reads(path)
    }

    public func change(in paths: [String]) -> SpotsChange {
        SpotsChange(reloads: paths.contains(where: reports), spots: spots(in: paths))
    }

    private func spots(in paths: [String]) -> Set<String> {
        let root = folder.url.path + "/"
        return Set(paths.compactMap { path in
            guard path.hasPrefix(root) else { return nil }
            let parts = path.dropFirst(root.count).split(separator: "/")
            guard let first = parts.first, (first as NSString).pathExtension == SpotPackage.fileExtension, !parts.contains(where: { $0.hasPrefix(".") }) else { return nil }
            return String(first)
        })
    }

    private static func real(_ path: String) -> String {
        if let resolved = realpath(path, nil) {
            defer { free(resolved) }
            return String(cString: resolved)
        }
        let parent = (path as NSString).deletingLastPathComponent
        guard parent != path else { return path }
        return (real(parent) as NSString).appendingPathComponent((path as NSString).lastPathComponent)
    }
}
