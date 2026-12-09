import Foundation
import Observation

@MainActor @Observable final class SpotsWindowPlace {
    var left: CGFloat = 0
    var top: CGFloat = 0
    var home = CGSize.zero
    var scale: CGFloat = 1
    var clip: CGRect?

    nonisolated deinit {}
}
