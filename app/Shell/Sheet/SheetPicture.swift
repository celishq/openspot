import OpenspotCore
import SwiftUI

struct SheetPicture: View {
    let arrived: SpotPictureStore.Key
    var fits = false
    var isShape = false
    @State private var followed: (from: SpotPictureStore.Key, changed: Double?)?
    @State private var loaded: (key: SpotPictureStore.Key, image: CGImage)?
    @State private var shape: (key: SpotPictureStore.Key, image: NSImage)?
    @State private var softened: (key: SpotPictureStore.Key, fitted: (image: CGImage, backdrop: CGImage))?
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
                } else if isShape {
                    if let image = SpotPictureStore.shared.cachedShape(key) ?? (shape?.key == key ? shape?.image : nil) {
                        Image(nsImage: image).renderingMode(.template).resizable().scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    }
                } else if fits, let fitted = SpotPictureStore.shared.cachedFitted(key) ?? (softened?.key == key ? softened?.fitted : nil) {
                    FittedPicture(image: fitted.image, backdrop: fitted.backdrop)
                } else if !fits, let image = SpotPictureStore.shared.cached(key) ?? (loaded?.key == key ? loaded?.image : nil) {
                    Image(decorative: image, scale: SpotTokens.pictureScale).resizable().scaledToFill()
                } else {
                    SpotTheme.ink.opacity(SpotTheme.fill)
                }
            }
            .task(id: key) {
                guard !isHeld else { return }
                if PictureFrames.moves(key.path), let frames = await SpotPictureStore.shared.frames(key) {
                    moving = (key, frames)
                } else if isShape {
                    if let image = await SpotPictureStore.shared.shape(key) { shape = (key, image) }
                } else if fits, let fitted = await SpotPictureStore.shared.fitted(key) {
                    softened = (key, fitted)
                } else if !fits, let image = await SpotPictureStore.shared.image(key) {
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
    let backdrop: CGImage

    var body: some View {
        Color.clear
            .overlay { Image(decorative: backdrop, scale: 1).resizable().scaledToFill().opacity(SpotTokens.peekBackdropStrength) }
            .clipped()
            .overlay { Image(decorative: image, scale: SpotTokens.pictureScale).resizable().scaledToFit() }
    }
}
