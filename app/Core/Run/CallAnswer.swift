import Foundation

public enum CallAnswer: Equatable, Sendable {
    case form(ItemForm)
    case shown
    case done
    case stopped
}

extension CallAnswer {
    var ends: Bool {
        self == .shown || self == .done
    }
}
