import Foundation

enum FrameSource {
    case process
    case host
    case inline

    init(_ spot: Spot) {
        if spot.host != nil {
            self = .host
        } else {
            self = spot.mode == .inline ? .inline : .process
        }
    }
}
