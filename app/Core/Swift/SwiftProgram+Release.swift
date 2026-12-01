import Foundation
import Synchronization

extension SwiftProgram {
    private static let released = Mutex<[String: (stamp: [Int], isReleased: Bool)]>([:])
    private static let releasedLimit = 256

    static func isReleased(_ program: URL) -> Bool {
        var root = program.deletingLastPathComponent()
        while root.pathExtension != SpotPackage.fileExtension {
            guard root.pathComponents.count > 1 else { return false }
            root = root.deletingLastPathComponent()
        }
        let proof = root.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.fileName)
        let stamp = FileStamp.readContent(at: program.path) + FileStamp.readContent(at: proof.path)
        if let kept = released.withLock({ $0[program.path] }), kept.stamp == stamp { return kept.isReleased }
        let path = String(program.path.dropFirst(root.path.count + 1))
        let isExecutable = FileManager.default.isExecutableFile(atPath: program.path)
        let isReleased = (try? Data(contentsOf: program)).map { data in
            SpotProof(installedIn: root)?.last.files.contains(Release.File(path: path, contents: data, isExecutable: isExecutable)) ?? false
        } ?? false
        released.withLock { kept in
            if kept.count >= releasedLimit { kept.removeAll() }
            kept[program.path] = (stamp, isReleased)
        }
        return isReleased
    }
}
