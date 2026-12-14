import CoreGraphics
import Foundation
import ImageIO

extension ChopFolder {
    static let shapeKind = "svg"
    static let heightName = "relief.png"
    static let reliefShapeName = "relief.svg"
    private static let sampleSide = 8

    public func place(_ file: URL, as layer: ChopLayer) throws {
        let isShape = file.pathExtension.lowercased() == Self.shapeKind
        let name: String
        let data: Data
        if isShape, layer.takesShapes {
            guard let read = try? Data(contentsOf: file) else { throw layer.refusal }
            name = layer == .shape ? Self.shapeName : Self.reliefShapeName
            data = read
        } else if !isShape, layer.takesPictures, let picture = Self.readPicture(file), let png = Self.png(of: picture) {
            name = layer == .relief ? (Self.isNormalMap(picture) ? Self.normalName : Self.heightName) : layer.names[0]
            data = png
        } else {
            throw layer.refusal
        }
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try remove(layer)
        try data.write(to: url.appendingPathComponent(name), options: .atomic)
    }

    public func remove(_ layer: ChopLayer) throws {
        for name in layer.names {
            let file = url.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: file.path) { try retire(file) }
        }
        try? FileManager.default.removeItem(at: url.appendingPathComponent(ChopFiles.fileName))
    }

    static func trash(_ file: URL) throws {
        try FileManager.default.trashItem(at: file, resultingItemURL: nil)
    }

    private static func readPicture(_ file: URL) -> CGImage? {
        CGImageSourceCreateWithURL(file as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
    }

    private static func png(of picture: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, PictureFormat.png.rawValue as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, picture, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    private static func isNormalMap(_ picture: CGImage) -> Bool {
        let side = sampleSide
        guard let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { return false }
        var sum = [0.0, 0.0, 0.0]
        for at in 0..<side * side { for part in 0..<3 { sum[part] += Double(pixels[at * 4 + part]) } }
        let mean = sum.map { $0 / Double(side * side) }
        return mean[2] > 180 && abs(mean[0] - 128) < 45 && abs(mean[1] - 128) < 45
    }
}
