import CoreGraphics
import OpenspotCore

struct HubFaceImage {
    let face: HubTileFace
    let size: CGSize
    let look: HubTileLook
    let image: CGImage

    var bytes: Int {
        image.bytesPerRow * image.height
    }

    func shows(_ other: HubTileFace, size: CGSize, look: HubTileLook) -> Bool {
        self.size == size && self.look == look && face == other
    }
}
