import Foundation

extension FileManager {
    func isProgram(atPath path: String) -> Bool {
        var facts = stat()
        return stat(path, &facts) == 0 && facts.st_mode & (facts.st_uid == getuid() ? S_IXUSR : 0o111) != 0
    }
}
