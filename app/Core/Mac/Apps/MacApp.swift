import Foundation

public struct MacApp: Equatable, Sendable, PrintedRecord {
    private enum CodingKeys: String, CodingKey {
        case id, name, pid, path
    }

    public let id: String
    public let name: String
    public let pid: pid_t
    public let path: String?
    public let isHidden: Bool

    public init(id: String, name: String? = nil, pid: pid_t, path: String? = nil, isHidden: Bool = false) {
        self.id = id
        self.name = name ?? path.map { (($0 as NSString).lastPathComponent as NSString).deletingPathExtension } ?? id.split(separator: ".").last.map(String.init) ?? id
        self.pid = pid
        self.path = path
        self.isHidden = isHidden
    }

    var blocks: [[(String, String?)]] {
        [[("item", id), ("title", name), ("pid", String(pid)), ("path", path)]]
    }
}
