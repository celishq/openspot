import CoreGraphics

struct HubTileImage {
    let card: HubTileCard
    let size: CGSize
    let isWhole: Bool
    let image: CGImage

    var bytes: Int {
        image.bytesPerRow * image.height
    }
}
