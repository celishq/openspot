import Foundation

extension PictureFile {
    var dark: PictureFile {
        let name = path as NSString
        return PictureFile(path: "\(name.deletingPathExtension).dark.\(name.pathExtension)")
    }

    public func find(isDark: Bool) -> PictureFile {
        isDark && FileManager.default.fileExists(atPath: dark.path) ? dark : self
    }
}
