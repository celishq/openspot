import Foundation

struct SiteIcon: Sendable {
    let file: URL

    init(of url: URL, in folder: CappedFolder) {
        file = folder.file(named: "\(url.host()?.lowercased() ?? "").icon.png")
    }

    func kept() -> URL? {
        FileManager.default.fileExists(atPath: file.path) ? file : nil
    }
}
