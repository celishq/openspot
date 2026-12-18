import OpenspotCore
import QuartzCore
import SwiftUI

extension EnvironmentValues {
    @Entry var scrollRest: ScrollRest?
}

@MainActor
final class ScrollRest {
    private static let pause = Duration.milliseconds(100)

    private var moved = -CFTimeInterval.infinity

    var isStill: Bool {
        CACurrentMediaTime() - moved > MotionTokens.scrollRest
    }

    func stir() {
        moved = CACurrentMediaTime()
    }

    func hold() {
        moved = .infinity
    }

    func settle() {
        moved = -.infinity
    }

    func still() async {
        while !isStill, !Task.isCancelled { try? await Task.sleep(for: Self.pause) }
    }
}
