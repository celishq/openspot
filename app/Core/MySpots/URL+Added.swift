import Foundation

extension URL {
    func take(added date: Date) throws {
        var list = attrlist()
        list.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        list.commonattr = attrgroup_t(ATTR_CMN_ADDEDTIME)
        let seconds = date.timeIntervalSince1970
        var time = timespec(tv_sec: Int(seconds), tv_nsec: Int((seconds - seconds.rounded(.down)) * 1_000_000_000))
        guard setattrlist(path, &list, &time, MemoryLayout<timespec>.size, 0) == 0 else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
    }
}
