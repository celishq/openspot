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
        let target = URL(fileURLWithPath: place)
        let handler = VNImageRequestHandler(url: URL(fileURLWithPath: path))
        guard let picture = subject(in: handler),
              let file = CGImageDestinationCreateWithURL(target as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { exit(1) }
        CGImageDestinationAddImage(file, picture, nil)
        exit(CGImageDestinationFinalize(file) ? 0 : 1)
    }

    private static func subject(in handler: VNImageRequestHandler) -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        guard (try? handler.perform([request])) != nil, let mask = request.results?.first,
              let buffer = try? mask.generateMaskedImage(ofInstances: mask.allInstances, from: handler, croppedToInstancesExtent: true)
        else { return nil }
        let image = CIImage(cvPixelBuffer: buffer)
        return CIContext().createCGImage(image, from: image.extent)
    }
}
