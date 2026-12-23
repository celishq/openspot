import Foundation
import Observation

/// Where the person writes on a sheet. SwiftUI drops the caret, or gives it to the name, when to-dos come or go as it
/// moves, so this keeps where it belongs and sends it back.
@MainActor @Observable
final class Caret {
    enum Focus: Hashable { case title, todo(UUID) }

    /// The to-do or the name that the person writes in.
    var focus: Focus? {
        didSet {
            guard focus != oldValue else { return }
            isLanded = focus == nil
            tries = 0
        }
    }
    /// Whether the caret has reached the focus.
    @ObservationIgnored private var isLanded = true
    @ObservationIgnored private var tries = 0

    /// Hears where SwiftUI put the caret, and says whether to send it to the focus again.
    func hear(_ place: Focus?) -> Bool {
        if place == focus {
            isLanded = true
            return false
        }
        if isLanded, place != nil {
            focus = place
            isLanded = true
            return false
        }
        tries += 1
        return tries <= 5
    }
}
