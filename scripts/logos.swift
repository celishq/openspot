import AppKit

let side = 256
let mean = 0.6
let longest = 0.74
let arguments = CommandLine.arguments

func canvas(_ side: Int) -> CGContext {
    CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func ink(of image: CGImage) -> CGRect {
    let side = max(image.width, image.height)
    let context = canvas(side)
    context.draw(image, in: CGRect(x: 0, y: side - image.height, width: image.width, height: image.height))
    let bytes = context.data!.bindMemory(to: UInt8.self, capacity: side * side * 4)
    var left = side, top = side, right = 0, bottom = 0
    for y in 0..<side {
        for x in 0..<side where bytes[(y * side + x) * 4 + 3] > 40 {
            left = min(left, x); right = max(right, x + 1); top = min(top, y); bottom = max(bottom, y + 1)
        }
    }
    return CGRect(x: left, y: top, width: right - left, height: bottom - top)
}

for (source, target) in zip(arguments.dropFirst().enumerated().filter { $0.offset % 2 == 0 }, arguments.dropFirst().enumerated().filter { $0.offset % 2 == 1 }) {
    guard let image = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: source.element)))?.cgImage else { fatalError("Cannot read \(source.element)") }
    let mark = ink(of: image)
    let square = mean * CGFloat(side) / (mark.width * mark.height).squareRoot()
    let scale = min(square, longest * CGFloat(side) / max(mark.width, mark.height))
    let context = canvas(side)
    context.interpolationQuality = .high
    let size = CGSize(width: mark.width * scale, height: mark.height * scale)
    context.draw(image.cropping(to: mark)!, in: CGRect(x: (CGFloat(side) - size.width) / 2, y: (CGFloat(side) - size.height) / 2, width: size.width, height: size.height))
    try NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: target.element))
}
