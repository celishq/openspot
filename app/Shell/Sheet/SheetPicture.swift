import OpenspotCore
import SwiftUI

struct SheetPicture: View {
    let arrived: SpotPictureStore.Key
    var fits = false
    var ink: SpotColor?
    var playsVideo: Bool?
    @State private var followed: (from: SpotPictureStore.Key, changed: Double?)?
    @State private var loaded: (key: SpotPictureStore.Key, image: CGImage)?
    @State private var shape: (key: SpotPictureStore.Key, colour: String, shape: SpotPictureStore.Shape)?
    @Environment(\.colorScheme) private var scheme
    @State private var softened: (key: SpotPictureStore.Key, fitted: (image: CGImage, backdrop: CGImage))?
    @State private var moving: (key: SpotPictureStore.Key, frames: PictureFrames)?
    @State private var stills: (key: SpotPictureStore.Key, frames: PictureFrames)?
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
                } else if let ink {
                    let colour = ink.hex(in: scheme)
                    if let drawn = SpotPictureStore.shared.cachedShape(key, colour: colour) ?? (shape?.key == key && shape?.colour == colour ? shape?.shape : nil) {
                        Image(nsImage: drawn.image).renderingMode(drawn.isTinted ? .template : .original).resizable().scaledToFit()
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
            .overlay {
                if let playsVideo, Thing.ContentType(ofPath: key.path) == .video, let frames = SpotPictureStore.shared.cachedStills(key) ?? (stills?.key == key ? stills?.frames : nil) {
                    SpotMovingPicture(frames: frames, gravity: fits ? .resizeAspect : .resizeAspectFill, isPlaying: playsVideo && isShown && moves && !isHeld)
                }
            }
            .task(id: Load(key: key, colour: ink?.hex(in: scheme))) {
                guard !isHeld else { return }
                if PictureFrames.moves(key.path), let frames = await SpotPictureStore.shared.frames(key) {
                    moving = (key, frames)
                } else if let colour = ink?.hex(in: scheme) {
                    if let drawn = await SpotPictureStore.shared.shape(key, colour: colour) { shape = (key, colour, drawn) }
                } else if fits, let fitted = await SpotPictureStore.shared.fitted(key) {
                    softened = (key, fitted)
                } else if !fits, let image = await SpotPictureStore.shared.image(key) {
                    loaded = (key, image)
                }
                if playsVideo != nil, Thing.ContentType(ofPath: key.path) == .video, let frames = await SpotPictureStore.shared.stills(key) {
                    stills = (key, frames)
                }
            }
            .task(id: arrived) {
                guard !isHeld else { return }
                for await changed in PictureFile(path: arrived.path).changes { followed = (arrived, changed) }
            }
    }
}

private struct Load: Hashable {
    let key: SpotPictureStore.Key
    let colour: String?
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
