import Foundation

extension SpotsFolder {
    func readBuilds() -> [SpotBuild] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        return names.sorted().filter { ($0 as NSString).pathExtension == SpotPackage.fileExtension }.compactMap { SpotBuild(folder: url.appendingPathComponent($0, isDirectory: true)) }
    }
}
