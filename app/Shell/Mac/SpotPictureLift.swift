import CoreImage
import Foundation
import ImageIO
import OpenspotCore
import UniformTypeIdentifiers
import Vision

enum SpotPictureLift {
    private static let limit: TimeInterval = 90

    static func lift(_ picture: URL, to place: URL) async -> Bool {
        guard let program = Bundle.main.executableURL else { return false }
        let process = ScriptProcess(url: program, arguments: ["helper", "lift", picture.path, place.path], limit: limit)
        do {
            for try await _ in process.start() {}
        } catch {
            return false
        }
        return FileManager.default.fileExists(atPath: place.path)
    }

    static func serve(_ path: String, to place: String) -> Never {
        guard let images = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { exit(1) }
        let target = URL(fileURLWithPath: place)
        let count = CGImageSourceGetCount(images)
        if count > 1 { exit(frames(of: images, count: count, to: target) ? 0 : 1) }
        let handler = VNImageRequestHandler(url: URL(fileURLWithPath: path))
        guard let picture = subject(in: handler, cropped: true),
              let file = CGImageDestinationCreateWithURL(target as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { exit(1) }
        CGImageDestinationAddImage(file, picture, nil)
        exit(CGImageDestinationFinalize(file) ? 0 : 1)
    }

    private static func frames(of images: CGImageSource, count: Int, to place: URL) -> Bool {
        guard let file = CGImageDestinationCreateWithURL(place as CFURL, UTType.gif.identifier as CFString, count, nil) else { return false }
        if let whole = CGImageSourceCopyProperties(images, nil) { CGImageDestinationSetProperties(file, whole) }
        var cut = 0
        for index in 0..<count {
            autoreleasepool {
                guard let frame = CGImageSourceCreateImageAtIndex(images, index, nil) else { return }
                let picture = subject(in: VNImageRequestHandler(cgImage: frame), cropped: false)
                if picture != nil { cut += 1 }
                guard let shown = picture ?? clear(like: frame) else { return }
                CGImageDestinationAddImage(file, shown, CGImageSourceCopyPropertiesAtIndex(images, index, nil))
            }
        }
        return cut > 0 && CGImageDestinationFinalize(file)
    }

    private static func subject(in handler: VNImageRequestHandler, cropped: Bool) -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        guard (try? handler.perform([request])) != nil, let mask = request.results?.first,
              let buffer = try? mask.generateMaskedImage(ofInstances: mask.allInstances, from: handler, croppedToInstancesExtent: cropped)
        else { return nil }
        let image = CIImage(cvPixelBuffer: buffer)
        return CIContext().createCGImage(image, from: image.extent)
    }

    private static func clear(like frame: CGImage) -> CGImage? {
        CGContext(data: nil, width: frame.width, height: frame.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
    }
}
