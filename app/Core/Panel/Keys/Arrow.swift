enum Arrow: String, CaseIterable {
    case left, up, right, down

    var dx: Int {
        switch self {
        case .left: -1
        case .right: 1
        case .up, .down: 0
        }
    }

    var dy: Int {
        switch self {
        case .up: -1
        case .down: 1
        case .left, .right: 0
        }
    }

    var isSide: Bool {
        dy == 0
    }
}
