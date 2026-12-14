import AppKit
import OpenspotCore
import os
import SwiftUI

struct SpotLiveMedia: NSViewRepresentable {
    let media: LiveMediaShelf
    let key: LiveMediaShelf.Key
    let isPlaying: Bool

    final class Stage: NSView {
        private enum Contents: @unchecked Sendable {
            case image(CGImage)
            case pixels(CVPixelBuffer)
        }

        private let picture = CALayer()
        private let movie = SpotMovieSession()
        private let latest = OSAllocatedUnfairLock<(contents: Contents?, isDue: Bool)>(initialState: (nil, false))
        private var shown: Contents?
        private var watch: (media: LiveMediaShelf, key: LiveMediaShelf.Key, id: UUID)?

        init() {
            super.init(frame: .zero)
            layer = picture
            wantsLayer = true
            picture.masksToBounds = true
            picture.contentsGravity = .resizeAspect
        }

        required init?(coder: NSCoder) { nil }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func take(_ live: SpotLiveMedia) {
            let isSame = watch.map { $0.media === live.media && $0.key == live.key } ?? false
            guard !live.isPlaying || !isSame else { return }
            stop()
            guard live.isPlaying else { return }
            movie.restart()
            let id = live.media.watch(live.key) { [weak self] frame in self?.arrive(frame) }
            watch = (live.media, live.key, id)
        }

        func stop() {
            guard let watch else { return }
            watch.media.unwatch(watch.key, watch.id)
            self.watch = nil
        }

        func end() {
            stop()
            movie.end {}
        }

        nonisolated private func arrive(_ frame: LiveFrame?) {
            switch frame {
            case .picture(let image):
                post(.image(image))
            case .movie(let sample):
                movie.take(sample) { [weak self] pixels, _ in self?.post(.pixels(pixels)) }
            case nil:
                movie.end { [weak self] in self?.post(nil) }
            }
        }

        nonisolated private func post(_ contents: Contents?) {
            let isDue = latest.withLock { latest in
                defer { latest = (contents, true) }
                return !latest.isDue
            }
            guard isDue else { return }
            DispatchQueue.main.async { [weak self] in self?.draw() }
        }

        private func draw() {
            shown = latest.withLock { latest in
                defer { latest.isDue = false }
                return latest.contents
            }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            switch shown {
            case .image(let image): picture.contents = image
            case .pixels(let pixels): picture.contents = CVPixelBufferGetIOSurface(pixels)?.takeUnretainedValue()
            case nil: picture.contents = nil
            }
            CATransaction.commit()
        }
    }

    func makeNSView(context: Context) -> Stage { Stage() }

    func updateNSView(_ stage: Stage, context: Context) { stage.take(self) }

    static func dismantleNSView(_ stage: Stage, coordinator: ()) { stage.end() }
}
