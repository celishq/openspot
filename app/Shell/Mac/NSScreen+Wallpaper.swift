import AppKit
import OpenspotCore
import UniformTypeIdentifiers

extension NSScreen {
    private static let movingWallpaper = "/System/Library/CoreServices/DefaultDesktop.heic"

    var wallpaper: Wallpaper? {
        desktop.map { Wallpaper(display: $0.id, picture: stillPicture?.path) }
    }

    func show(_ wallpaper: Wallpaper) -> Bool {
        guard let picture = wallpaper.picture, picture != stillPicture?.path else { return true }
        guard FileManager.default.fileExists(atPath: picture) else { return false }
        let options = NSWorkspace.shared.desktopImageOptions(for: self) ?? [:]
        return (try? NSWorkspace.shared.setDesktopImageURL(URL(fileURLWithPath: picture), for: self, options: options)) != nil
    }

    private var stillPicture: URL? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: self), url.path != Self.movingWallpaper else { return nil }
        return UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true ? url : nil
    }
}
