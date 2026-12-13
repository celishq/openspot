import CoreGraphics
import Foundation
import ImageIO

public enum PictureFormat: String, Equatable, Sendable {
    case png = "public.png"
    case jpeg = "public.jpeg"
    case heic = "public.heic"
    case tiff = "public.tiff"

    private static let heicBrands: Set<String> = ["heic", "heix", "mif1"]

    init?(word: String) {
        switch word {
        case "png": self = .png
        case "jpg": self = .jpeg
        case "heic": self = .heic
        default: return nil
        }
    }

    init?(pathExtension: String) {
        switch pathExtension.lowercased() {
        case "png": self = .png
        case "jpg", "jpeg": self = .jpeg
        case "heic": self = .heic
        default: return nil
        }
    }

    public init?(bytes: Data) {
        let head = [UInt8](bytes.prefix(12))
        if head.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
            self = .png
        } else if head.starts(with: [0xFF, 0xD8, 0xFF]) {
            self = .jpeg
        } else if head.starts(with: [0x49, 0x49, 0x2A, 0x00]) || head.starts(with: [0x4D, 0x4D, 0x00, 0x2A]) {
            self = .tiff
        } else if head.count == 12, String(decoding: head[4..<8], as: UTF8.self) == "ftyp", Self.heicBrands.contains(String(decoding: head[8..<12], as: UTF8.self)) {
            self = .heic
        } else {
            return nil
        }
    }

    public var pathExtension: String {
        switch self {
        case .png: "png"
        case .jpeg: "jpg"
        case .heic: "heic"
        case .tiff: "tiff"
        }
    }

    public func data(of picture: ScreenPicture) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, rawValue as CFString, 1, nil) else { return nil }
        let properties = [kCGImagePropertyDPIWidth: 72 * picture.scale, kCGImagePropertyDPIHeight: 72 * picture.scale] as CFDictionary
        CGImageDestinationAddImage(destination, picture.image, properties)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    public static func png(of bytes: Data, side: Int) -> Data? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil), CGImageSourceGetCount(source) > 0 else { return nil }
        let largest = (0..<CGImageSourceGetCount(source)).max { width(at: $0, in: source) < width(at: $1, in: source) } ?? 0
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, largest, options as CFDictionary) else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, png.rawValue as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    private static func width(at index: Int, in source: CGImageSource) -> Int {
        (CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any])?[kCGImagePropertyPixelWidth] as? Int ?? 0
    }
}
