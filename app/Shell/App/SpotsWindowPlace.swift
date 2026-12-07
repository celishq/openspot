import Foundation
import Observation

@MainActor @Observable final class SpotsWindowPlace {
    var left: CGFloat = 0
    var top: CGFloat = 0
    var screen: CGSize?
    var home = CGSize.zero
    var glimpse: DesktopPicture?
    var desktop: DesktopPicture?
    var soft: DesktopPicture?

    nonisolated deinit {}
}
