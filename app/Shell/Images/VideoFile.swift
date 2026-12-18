import AVFoundation
import OpenspotCore

struct VideoFile: Sendable {
    let path: String

    func stills(side: Int) async -> PictureFrames? {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        guard let duration = try? await asset.load(.duration), duration.seconds > 0 else { return nil }
        let step = CMTimeMultiplyByRatio(duration, multiplier: 1, divisor: Int32(SpotTokens.videoStills))
        let still = generator(of: asset, side: side, tolerance: CMTimeMultiplyByRatio(step, multiplier: 1, divisor: 2))
        var images: [CGImage] = []
        for index in 0..<SpotTokens.videoStills {
            if let image = try? await still.image(at: CMTimeMultiply(step, multiplier: Int32(index))).image { images.append(image) }
        }
        guard let first = images.first else { return nil }
        return PictureFrames(images: images, delays: Array(repeating: MotionTokens.videoStill, count: images.count), size: CGSize(width: first.width, height: first.height))
    }

    func firstStill(side: Int) async -> CGImage? {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        return try? await generator(of: asset, side: side, tolerance: .zero).image(at: .zero).image
    }

    private func generator(of asset: AVURLAsset, side: Int, tolerance: CMTime) -> AVAssetImageGenerator {
        let still = AVAssetImageGenerator(asset: asset)
        still.appliesPreferredTrackTransform = true
        still.maximumSize = CGSize(width: side, height: side)
        still.requestedTimeToleranceBefore = tolerance
        still.requestedTimeToleranceAfter = tolerance
        return still
    }
}
