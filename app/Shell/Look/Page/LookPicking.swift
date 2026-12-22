import Observation
import SwiftUI

@MainActor @Observable
final class LookPicking {
    static let shared = LookPicking()

    var isChoosing = false
    var before: URL?
    var picked: URL?
    @ObservationIgnored var cancel: () -> Void = {}
    @ObservationIgnored var use: () -> Void = {}

    func start(from worn: URL?, cancel: @escaping () -> Void, use: @escaping () -> Void) {
        before = worn
        picked = worn
        self.cancel = cancel
        self.use = use
        isChoosing = true
    }

    func take(_ worn: URL?) {
        if picked != worn { picked = worn }
    }

    func end() {
        if isChoosing { isChoosing = false }
        cancel = {}
        use = {}
    }
}
