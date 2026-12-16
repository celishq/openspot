import AppKit

@MainActor
struct LayerPicture {
    let size: CGSize
    let scale: CGFloat
    let space: CGColorSpace?

    init(size: CGSize, in window: NSWindow) {
        self.size = size
        scale = window.backingScaleFactor
        space = window.colorSpace?.cgColorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)
    }

    func image(_ draw: () -> Void) -> CGImage? {
        let width = Int((size.width * scale).rounded(.up))
        let height = Int((size.height * scale).rounded(.up))
        let layout = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard width > 0, height > 0, let space, let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: layout) else { return nil }
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        let former = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        draw()
        NSGraphicsContext.current = former
        return context.makeImage()
    }
}
