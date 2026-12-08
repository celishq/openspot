import AppKit
import IOSurface
import SwiftUI

struct DesktopLayer: NSViewRepresentable {
    let surface: IOSurface

    final class Stage: NSView {
        private let picture = CALayer()
        private var surface: IOSurface?

        init() {
            super.init(frame: .zero)
            layer = picture
            wantsLayer = true
            picture.masksToBounds = true
            picture.contentsGravity = .resizeAspectFill
        }

        required init?(coder: NSCoder) { nil }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func take(_ surface: IOSurface) {
            guard self.surface !== surface else { return }
            self.surface = surface
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            picture.contents = surface
            CATransaction.commit()
        }
    }

    func makeNSView(context: Context) -> Stage {
        let stage = Stage()
        stage.take(surface)
        return stage
    }

    func updateNSView(_ stage: Stage, context: Context) {
        stage.take(surface)
    }
}
