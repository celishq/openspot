import Foundation

public struct FileKinds: Equatable, Sendable {
    public enum Kind: Sendable {
        case file
        case folder
    }

    public struct Disk: Sendable {
        public init() {}

        public func read(_ paths: [String]) -> FileKinds {
            var kinds: [String: Kind] = [:]
            var stamps: [String: Stamp] = [:]
            for path in paths {
                var isFolder: ObjCBool = false
                guard FileManager.default.fileExists(atPath: path, isDirectory: &isFolder) else { continue }
                kinds[path] = isFolder.boolValue ? .folder : .file
                let facts = try? FileManager.default.attributesOfItem(atPath: path)
                stamps[path] = Stamp(size: isFolder.boolValue ? nil : (facts?[.size] as? NSNumber)?.int64Value, modified: facts?[.modificationDate] as? Date)
            }
            return FileKinds(paths, kinds: kinds, stamps: stamps)
        }
    }

    public struct Stamp: Equatable, Sendable {
        let size: Int64?
        let modified: Date?
    }

    public let paths: [String]
    private let kinds: [String: Kind]
    private let stamps: [String: Stamp]

    public init(_ paths: [String] = [], kinds: [String: Kind] = [:], stamps: [String: Stamp] = [:]) {
        self.paths = paths
        self.kinds = kinds
        self.stamps = stamps
    }

    func stamp(of path: String) -> Stamp? {
        stamps[path]
    }

    func kind(of path: String) -> Kind? {
        kinds[path]
    }
}
