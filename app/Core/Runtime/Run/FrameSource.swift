import Foundation

enum FrameSource {
    case process
    case host
    case inline
    case server(SpotServer)
    case standIn((Call) -> Void)

    init(_ spot: Spot) {
        if spot.host != nil {
            self = .host
        } else {
            self = spot.mode == .inline ? .inline : .process
        }
    }

    var isInline: Bool {
        if case .inline = self { return true }
        return false
    }

    var isHost: Bool {
        if case .host = self { return true }
        return false
    }
}
