import CoreImage
import OpenspotCore
import SwiftUI

struct SheetPicture: View {
    let arrived: SpotPictureStore.Key
    var fits = false
    @State private var followed: (from: SpotPictureStore.Key, changed: Double?)?
    @State private var loaded: (key: SpotPictureStore.Key, image: CGImage)?
    @State private var moving: (key: SpotPictureStore.Key, frames: PictureFrames)?
    @Environment(\.spotIsHeld) private var isHeld
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotViewPlace) private var place

    private var key: SpotPictureStore.Key {
        followed.flatMap { $0.from == arrived ? SpotPictureStore.Key(path: arrived.path, changed: $0.changed) : nil } ?? arrived
    }

    var body: some View {
        let key = key
        Color.clear
            .overlay {
                if PictureFrames.moves(key.path), let frames = SpotPictureStore.shared.cachedFrames(key) ?? (moving?.key == key ? moving?.frames : nil) {
                    SpotMovingPicture(frames: frames, gravity: fits ? .resizeAspect : .resizeAspectFill, isPlaying: place.plays(isShown: isShown, moves: moves) && !isHeld)
                } else if let image = SpotPictureStore.shared.cached(key) ?? (loaded?.key == key ? loaded?.image : nil) {
                    if fits {
                        FittedPicture(image: image)
                    } else {
                        Image(decorative: image, scale: SpotTokens.pictureScale).resizable().scaledToFill()
                    }
                } else {
                    SpotTheme.ink.opacity(SpotTheme.fill)
                }
            }
            .task(id: key) {
                guard !isHeld else { return }
                if PictureFrames.moves(key.path), let frames = await SpotPictureStore.shared.frames(key) {
                    moving = (key, frames)
                } else if let image = await SpotPictureStore.shared.image(key) {
                    loaded = (key, image)
                }
            }
            .task(id: arrived) {
                guard !isHeld else { return }
                for await changed in PictureFile(path: arrived.path).changes { followed = (arrived, changed) }
            }
    }
}

private struct FittedPicture: View {
    let image: CGImage
    @State private var backdrop: CGImage?

    var body: some View {
        let picture = Image(decorative: image, scale: SpotTokens.pictureScale).resizable()
        Color.clear
            .overlay {
                if let backdrop {
                    Image(decorative: backdrop, scale: 1).resizable().scaledToFill().opacity(SpotTokens.peekBackdropStrength)
                }
            }
            .clipped()
            .overlay { picture.scaledToFit() }
            .task(id: ObjectIdentifier(image)) { [image] in
                backdrop = await Task.detached(priority: .userInitiated) { Self.softened(image) }.value
            }
    }

    nonisolated private static func softened(_ image: CGImage) -> CGImage? {
        let input = CIImage(cgImage: image)
        let scale = SpotTokens.peekBackdropSide / CGFloat(max(image.width, image.height, 1))
        let small = input.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let soft = small.clampedToExtent().applyingGaussianBlur(sigma: SpotTokens.peekBackdropBlur).cropped(to: small.extent)
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(soft, from: soft.extent)
    }
}
