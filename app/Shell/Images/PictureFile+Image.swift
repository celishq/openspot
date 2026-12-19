import AppKit
import ImageIO
import OpenspotCore
import Synchronization

extension PictureFile {
    static let sealed = Mutex<(@Sendable (String) -> Data?)?>(nil)

    private var source: CGImageSource? {
        guard let id = Icon(text: path)?.timelineEntry else { return CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) }
        return Self.sealed.withLock { $0 }?(id).flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }
    }

    func image(shortSide: Int) -> CGImage? {
        if let source, CGImageSourceGetCount(source) > 0 {
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
            let width = properties?[kCGImagePropertyPixelWidth] as? Int ?? 0
            let height = properties?[kCGImagePropertyPixelHeight] as? Int ?? 0
            let short = min(width, height)
            let long = max(width, height)
            let filled = short > shortSide ? long * shortSide / short : long
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: max(filled, 1)
            ]
            if short > 0, let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) { return image }
        }
        guard let picture = NSImage(contentsOfFile: path), picture.size.width > 0, picture.size.height > 0 else { return nil }
        let size = picture.size
        let fill = max(1, min(CGFloat(shortSide) / min(size.width, size.height), CGFloat(2 * shortSide) / max(size.width, size.height)))
        var rect = CGRect(x: 0, y: 0, width: max((size.width * fill).rounded(), 1), height: max((size.height * fill).rounded(), 1))
        return picture.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
}
