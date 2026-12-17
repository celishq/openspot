import Foundation

extension URL {
    func dropQuarantine() {
        let files = [self] + (FileManager.default.enumerator(at: self, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? [])
        for file in files where FileManager.default.isExecutableFile(atPath: file.path) {
            removexattr(file.path, "com.apple.quarantine", XATTR_NOFOLLOW)
        }
    }
}
