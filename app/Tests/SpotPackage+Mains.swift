import Foundation
@testable import OpenspotCore

extension SpotPackage {
    init(naming files: [File]) throws {
        try self.init(files: Self.namingMains(files))
    }

    static func namingMains(_ files: [File]) -> [File] {
        var named = files
        let folders = Set(files.map { ($0.path as NSString).deletingLastPathComponent }.filter { ($0 as NSString).pathExtension == fileExtension })
        for folder in folders.sorted() {
            let stem = ((folder as NSString).lastPathComponent as NSString).deletingPathExtension
            let program = files.first { file in
                (file.path as NSString).deletingLastPathComponent == folder && (file.isExecutable || (file.path as NSString).pathExtension == SpotFile.inlineExtension)
                    && ((file.path as NSString).lastPathComponent as NSString).deletingPathExtension == stem
            }
            guard let program else { continue }
            let name = (program.path as NSString).lastPathComponent
            let path = "\(folder)/\(Manifest.fileName)"
            let text = (files.first { $0.path == path }?.text ?? "").naming(main: name)
            named.removeAll { $0.path == path }
            named.append(File(path: path, isExecutable: false, contents: Data(text.utf8)))
        }
        return named
    }
}
