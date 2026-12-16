import Foundation

extension URL {
    func put(inPlaceOf place: URL) throws {
        if renamex_np(path, place.path, UInt32(RENAME_SWAP)) == 0 { return }
        let fault = errno
        if fault == ENOTSUP {
            try FileManager.default.moveItem(at: place, to: deletingLastPathComponent().appendingPathComponent("old", isDirectory: true))
        } else if fault != ENOENT {
            throw POSIXError(.init(rawValue: fault) ?? .EIO)
        }
        try FileManager.default.moveItem(at: self, to: place)
    }
}
