import Foundation

extension SpotsFolder {
    func readBuilds() -> [SpotBuild] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        return names.sorted().filter { ($0 as NSString).pathExtension == SpotPackage.fileExtension }.compactMap { SpotBuild(folder: url.appendingPathComponent($0, isDirectory: true)) }
    }

    func readFolder(of id: String) -> URL? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        return names.sorted().filter { ($0 as NSString).pathExtension == SpotPackage.fileExtension }
            .map { url.appendingPathComponent($0, isDirectory: true) }
            .first { (Manifest(folder: $0).id ?? $0.deletingPathExtension().lastPathComponent) == id }
    }
}
