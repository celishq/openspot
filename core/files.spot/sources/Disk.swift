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
    func isFolder(_ path: String) -> Bool
    /// The text of a small file, or nil when it is missing or can't be read.
    func text(of path: String) -> String?
    /// Whether a folder says that it can be made again: it holds a `CACHEDIR.TAG`, or Time Machine leaves it out.
    func isCache(_ folder: String) -> Bool
    /// Whether a folder is the top of a git repo.
    func isRepo(_ folder: String) -> Bool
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

    func isFolder(_ path: String) -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isFolder) && isFolder.boolValue
    }

    func text(of path: String) -> String? {
        FileManager.default.contents(atPath: path).map { String(decoding: $0, as: UTF8.self) }
    }

    func isCache(_ folder: String) -> Bool {
        getxattr(folder, "com.apple.metadata:com_apple_backup_excludeItem", nil, 0, 0, 0) > 0
            || text(of: folder + "/CACHEDIR.TAG")?.hasPrefix("Signature: 8a477f597d28d172789f06886806bc55") == true
    }

    func isRepo(_ folder: String) -> Bool {
        FileManager.default.fileExists(atPath: folder + "/.git")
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
