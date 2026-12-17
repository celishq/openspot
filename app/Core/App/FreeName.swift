import Foundation

public struct FreeName: Sendable {
    public let base: String
    public let stem: String
    public let start: Int?
    public let joint: String

    public init(_ base: String, stem: String? = nil, from start: Int? = nil, joined joint: String = " ") {
        self.base = base
        self.stem = stem ?? base
        self.start = start
        self.joint = joint
    }

    public func first(isTaken: (String) -> Bool) -> String {
        if start == nil, !isTaken(base) { return base }
        return ((start ?? 2)...).lazy.map { "\(stem)\(joint)\($0)" }.first { !isTaken($0) } ?? base
    }

    public func first(in folder: URL, kind: String, isFolder: Bool = false) -> URL {
        let name = first { FileManager.default.fileExists(atPath: folder.appendingPathComponent("\($0).\(kind)").path) }
        return folder.appendingPathComponent("\(name).\(kind)", isDirectory: isFolder)
    }
}
