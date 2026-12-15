import AppKit
import OpenspotCore

final class HubTileLayer: CALayer {
    nonisolated(unsafe) private var paint: (@MainActor () -> Void)?

    @MainActor
    func show(_ face: HubTileFace, size: CGSize, isPicked: Bool, in appearance: NSAppearance) {
        paint = {
            appearance.performAsCurrentDrawingAppearance {
                HubTilePrint(face: face, size: size, isPicked: isPicked).draw()
            }
        }
        setNeedsDisplay()
    }

    override func draw(in context: CGContext) {
        guard let paint else { return }
        if !contentsAreFlipped() {
            context.translateBy(x: 0, y: bounds.height)
            context.scaleBy(x: 1, y: -1)
        }
        let former = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        MainActor.assumeIsolated { paint() }
        NSGraphicsContext.current = former
    }

    override func action(forKey event: String) -> (any CAAction)? {
        nil
    }
}
