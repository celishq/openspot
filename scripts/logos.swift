import AppKit

struct Outline {
    let box: CGRect
    let hull: CGFloat
    let ink: CGFloat
}

let side = 256
let reach = 0.59
let heaviness = 0.12
let longest = 0.68
let longestWide = 0.76
let arguments = Array(CommandLine.arguments.dropFirst())

func canvas(_ side: Int) -> CGContext {
    CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func cross(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> CGFloat {
    (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
}

func half(_ points: [CGPoint]) -> [CGPoint] {
    points.reduce(into: []) { chain, point in
        while chain.count > 1, cross(chain[chain.count - 2], chain[chain.count - 1], point) <= 0 { chain.removeLast() }
        chain.append(point)
    }
}

func area(of points: [CGPoint]) -> CGFloat {
    let chain = half(points).dropLast() + half(points.reversed()).dropLast()
    let next = chain.dropFirst() + chain.prefix(1)
    return abs(zip(chain, next).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y }) / 2
}

func outline(of image: CGImage) -> Outline {
    let side = max(image.width, image.height)
    let context = canvas(side)
    context.draw(image, in: CGRect(x: 0, y: side - image.height, width: image.width, height: image.height))
    let bytes = context.data!.bindMemory(to: UInt8.self, capacity: side * side * 4)
    var columns: [(x: Int, top: Int, bottom: Int)] = []
    var ink: CGFloat = 0
    for x in 0..<side {
        let rows = (0..<side).filter { bytes[($0 * side + x) * 4 + 3] > 40 }
        guard let top = rows.first, let bottom = rows.last else { continue }
        ink += CGFloat(rows.count)
        columns.append((x, top, bottom + 1))
    }
    let left = columns.first!.x, right = columns.last!.x + 1
    let top = columns.map(\.top).min()!, bottom = columns.map(\.bottom).max()!
    let corners = columns.flatMap { column in
        [(column.x, column.top), (column.x, column.bottom), (column.x + 1, column.top), (column.x + 1, column.bottom)].map { CGPoint(x: $0.0, y: $0.1) }
    }
    let sorted = corners.sorted { ($0.x, $0.y) < ($1.x, $1.y) }
    return Outline(box: CGRect(x: left, y: top, width: right - left, height: bottom - top), hull: area(of: sorted), ink: ink)
}

func drawn(_ image: CGImage, isFull: Bool) -> CGImage {
    let context = canvas(side)
    context.interpolationQuality = .high
    let whole = CGFloat(side)
    guard !isFull else {
        context.draw(image, in: CGRect(x: 0, y: 0, width: whole, height: whole))
        return context.makeImage()!
    }
    let mark = outline(of: image)
    let length = max(mark.box.width, mark.box.height)
    let even = reach * whole / (mark.hull.squareRoot() * length).squareRoot() * pow(mark.hull / mark.ink, heaviness / 2)
    let limit = mark.box.width > 2 * mark.box.height ? longestWide : longest
    let scale = min(even, limit * whole / length)
    let size = CGSize(width: mark.box.width * scale, height: mark.box.height * scale)
    context.draw(image.cropping(to: mark.box)!, in: CGRect(x: (whole - size.width) / 2, y: (whole - size.height) / 2, width: size.width, height: size.height))
    return context.makeImage()!
}

for source in arguments.dropFirst() {
    let file = URL(fileURLWithPath: source)
    guard let image = NSBitmapImageRep(data: try Data(contentsOf: file))?.cgImage else { fatalError("Cannot read \(source)") }
    let picture = drawn(image, isFull: file.deletingLastPathComponent().lastPathComponent == "full")
    let target = URL(fileURLWithPath: arguments[0]).appendingPathComponent(file.lastPathComponent)
    try NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:])!.write(to: target)
}
