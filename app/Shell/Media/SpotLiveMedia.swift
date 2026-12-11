import AppKit
import OpenspotCore
import os
import SwiftUI

struct SpotLiveMedia: NSViewRepresentable {
    let media: LiveMediaShelf
    let key: LiveMediaShelf.Key
    let isPlaying: Bool

    final class Stage: NSView {
        private let picture = CALayer()
        private let latest = OSAllocatedUnfairLock<(image: CGImage?, isDue: Bool)>(initialState: (nil, false))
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
            let id = live.media.watch(live.key) { [weak self] image in self?.arrive(image) }
            watch = (live.media, live.key, id)
        }

        func stop() {
            guard let watch else { return }
            watch.media.unwatch(watch.key, watch.id)
            self.watch = nil
        }

        private func arrive(_ image: CGImage?) {
            let isDue = latest.withLock { latest in
                defer { latest = (image, true) }
                return !latest.isDue
            }
            guard isDue else { return }
            DispatchQueue.main.async { [weak self] in self?.draw() }
        }

        private func draw() {
            let image = latest.withLock { latest in
                defer { latest.isDue = false }
                return latest.image
            }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            picture.contents = image
            CATransaction.commit()
        }
    }

    func makeNSView(context: Context) -> Stage { Stage() }

    func updateNSView(_ stage: Stage, context: Context) { stage.take(self) }

    static func dismantleNSView(_ stage: Stage, coordinator: ()) { stage.stop() }
}
