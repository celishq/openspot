import AVKit
import OpenspotCore
import SwiftUI

struct SpotMedia: View {
    private enum Content {
        case picture(NSImage)
        case frames(PictureFrames)
        case video(AVPlayer, size: CGSize)
    }

    private static let pictures: Set<String> = ["png", "jpg", "jpeg", "gif"]
    private static let videos: Set<String> = ["mov", "mp4"]
    private static var edge: SpotRoundShape { SpotRoundShape(radius: SpotTokens.mediaRadius) }

    let source: String
    var view: String?
    @State private var media = SourcedMedia<Content>()
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotViewPlace) private var place

    private var kind: String {
        (URL(string: source)?.path ?? source).split(separator: ".").last.map { $0.lowercased() } ?? ""
    }

    var body: some View {
        if LiveMediaShelf.isLive(source), let media = place.model?.runs.media, let spot = view.flatMap(media.spot(ofView:)) {
            SpotLiveMedia(media: media, key: LiveMediaShelf.Key(spot: spot, name: source), isPlaying: place.plays(isShown: isShown, moves: moves))
                .clipShape(Self.edge)
        } else if view != nil, WebPictures.isWeb(source) {
            Color.clear.frame(height: 0)
        } else {
            shown.spotLoad(id: source) {
                let content = await load()
                if !Task.isCancelled { media.take(content, of: source) }
            }
        }
    }

    private var shown: some View {
        ZStack {
            switch media.content(of: source) {
            case .frames(let frames):
                SpotMovingPicture(frames: frames, gravity: .resizeAspect, isPlaying: place.plays(isShown: isShown, moves: moves))
                    .aspectRatio(frames.size, contentMode: .fit)
                    .frame(maxWidth: frames.size.width)
                    .clipShape(Self.edge)
            case .picture(let picture):
                Image(nsImage: picture)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: picture.size.width)
                    .clipShape(Self.edge)
            case .video(let player, let size):
                VideoPlayer(player: player)
                    .aspectRatio(size, contentMode: .fit)
                    .frame(maxWidth: size.width)
                    .clipShape(Self.edge)
            case nil:
                if WebPictures.isWeb(source), Self.videos.contains(kind), let url = URL(string: source) {
                    Link(destination: url) { Label("Watch the video", systemImage: "play.rectangle") }
                } else {
                    Color.clear.frame(height: 0)
                }
            }
        }
    }

    private func load() async -> Content? {
        let kind = kind
        if PictureFrames.moves(source), let frames = await SpotPictureStore.shared.frames(SpotPictureStore.Key(path: source, changed: nil)) {
            return .frames(frames)
        }
        if Self.pictures.contains(kind), let path = await WebPictures.shared.path(of: source) {
            return await Task.detached(priority: .userInitiated) { NSImage(contentsOfFile: path) }.value.map(Content.picture)
        }
        guard Self.videos.contains(kind), !WebPictures.isWeb(source) else { return nil }
        let asset = AVURLAsset(url: URL(fileURLWithPath: source))
        guard let track = try? await asset.loadTracks(withMediaType: .video).first, let size = try? await track.load(.naturalSize), size.width > 0 else { return nil }
        return .video(AVPlayer(playerItem: AVPlayerItem(asset: asset)), size: size)
    }
}
