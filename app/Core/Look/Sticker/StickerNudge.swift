import CoreGraphics
import Foundation

public enum StickerNudge {
    public enum Arrow: Hashable, Sendable {
        case left, right, up, down
    }

    public static func arrow(of keyCode: UInt16) -> Arrow? {
        switch keyCode {
        case 123: .left
        case 124: .right
        case 125: .down
        case 126: .up
        default: nil
        }
    }

    public static func step(_ arrows: Set<Arrow>, length: CGFloat) -> CGSize {
        let x: CGFloat = (arrows.contains(.right) ? 1 : 0) - (arrows.contains(.left) ? 1 : 0)
        let y: CGFloat = (arrows.contains(.down) ? 1 : 0) - (arrows.contains(.up) ? 1 : 0)
        return CGSize(width: x * length, height: y * length)
    }

    public static func speed(after held: TimeInterval, isFast: Bool) -> CGFloat {
        guard held > SpotTokens.skinsNudgeWait else { return 0 }
        let speed = min(SpotTokens.skinsNudgeTop, SpotTokens.skinsNudgeSpeed + SpotTokens.skinsNudgeGrowth * (held - SpotTokens.skinsNudgeWait))
        return speed * (isFast ? SpotTokens.skinsNudgeShift : 1)
    }
}
