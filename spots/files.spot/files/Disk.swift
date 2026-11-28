import Foundation

/// The folders and the dates of files, as the disk has them.
protocol Disk {
    /// The paths of the files and folders right inside a folder, hidden ones too, or none when it can't be read.
    func children(of folder: String) -> [String]
    /// The dates of a file, with no opened date, or nil when it is gone.
    func stamp(of path: String) -> Stamp?
    /// The app that saved a file it downloaded or took in, such as `Telegram` or `sharingd` for AirDrop, as macOS stamps
    /// it, or nil when no app stamped it.
    func source(of path: String) -> String?
}

/// The Mac's own disk. A file's added date is the date it came into its folder, which a download, a move and a copy all
/// set, and its creation date when the disk keeps none.
struct MacDisk: Disk {
    func children(of folder: String) -> [String] {
        let url = URL(fileURLWithPath: folder, isDirectory: true)
        let found = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.addedToDirectoryDateKey, .creationDateKey, .contentModificationDateKey])
        return (found ?? []).map { url.appendingPathComponent($0.lastPathComponent).path }
    }

    func stamp(of path: String) -> Stamp? {
        let values = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.addedToDirectoryDateKey, .creationDateKey, .contentModificationDateKey])
        guard let values, let modified = values.contentModificationDate else { return nil }
        return Stamp(added: values.addedToDirectoryDate ?? values.creationDate ?? modified, modified: modified)
    }

    func source(of path: String) -> String? {
        let size = getxattr(path, "com.apple.quarantine", nil, 0, 0, 0)
        guard size > 0 else { return nil }
        var bytes = [UInt8](repeating: 0, count: size)
        guard getxattr(path, "com.apple.quarantine", &bytes, size, 0, 0) == size else { return nil }
        let fields = String(decoding: bytes, as: UTF8.self).split(separator: ";", omittingEmptySubsequences: false)
        return fields.count > 2 && !fields[2].isEmpty ? String(fields[2]) : nil
    }
}
