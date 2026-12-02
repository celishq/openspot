import AppKit

let file = URL(fileURLWithPath: CommandLine.arguments[1])
let windowWidth = Double(CommandLine.arguments[2]) ?? 0
let sidebar = Double(CommandLine.arguments[3]) ?? 0
let margin = Double(CommandLine.arguments[4]) ?? 0

guard let source = CGImageSourceCreateWithURL(file as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
      let space = CGColorSpace(name: CGColorSpace.sRGB), windowWidth > 0 else {
    print("\(file.lastPathComponent): no picture to check")
    exit(1)
}
let width = image.width
let height = image.height
var bytes = [UInt8](repeating: 0, count: width * height * 4)
guard let context = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { exit(1) }
context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

let scale = Double(width) / windowWidth
let left = Int((sidebar + margin / 2) * scale)
let right = width - Int(margin / 2 * scale)
let rows = Int(Double(height) * 0.15)..<height

func pixel(_ x: Int, _ y: Int) -> [UInt8] {
    let at = (y * width + x) * 4
    return Array(bytes[at..<at + 4])
}

let crossed = rows.filter { pixel(left, $0) != pixel(right, $0) }.count
print("\(file.lastPathComponent): \(rows.count) rows checked, \(crossed) reach the right margin")
exit(crossed == 0 ? 0 : 1)
