import Foundation

extension URL {
    func spotFile(_ id: String, extension kind: String = "sh") -> URL {
        let parts = id.split(separator: "/").map(String.init)
        let name = parts.first ?? id
        return appendingPathComponent("\(name).spot", isDirectory: true).appendingPathComponent("\(parts.last ?? id).\(kind)")
    }

    func take(added date: Date) throws {
        var list = attrlist()
        list.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        list.commonattr = attrgroup_t(ATTR_CMN_ADDEDTIME)
        let seconds = date.timeIntervalSince1970
        var time = timespec(tv_sec: Int(seconds), tv_nsec: Int((seconds - seconds.rounded(.down)) * 1_000_000_000))
        guard setattrlist(path, &list, &time, MemoryLayout<timespec>.size, 0) == 0 else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
    }
}

extension String {
    var inSpotFolder: String {
        let parts = split(separator: "/", maxSplits: 1).map(String.init)
        if parts.count > 1 { return parts[0].hasSuffix(".spot") ? self : "\(parts[0]).spot/\(parts[1])" }
        return "\(prefix { $0 != "." }).spot/\(self)"
    }
}
