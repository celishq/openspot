import AppKit
import SwiftUI

struct DesktopLayer: NSViewRepresentable {
    let image: CGImage

    final class Stage: NSView {
        private let picture = CALayer()
        private var image: CGImage?

        init() {
            super.init(frame: .zero)
            layer = picture
            wantsLayer = true
            picture.masksToBounds = true
            picture.contentsGravity = .resizeAspectFill
        }

        required init?(coder: NSCoder) { nil }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func take(_ image: CGImage) {
            guard self.image !== image else { return }
            self.image = image
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            picture.contents = image
            CATransaction.commit()
        }
    }

    func makeNSView(context: Context) -> Stage {
        let stage = Stage()
        stage.take(image)
        return stage
    }

    func updateNSView(_ stage: Stage, context: Context) {
        stage.take(image)
    }
}
