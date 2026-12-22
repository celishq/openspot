import CoreGraphics
import OpenspotCore

struct SpotSkinPose: Equatable, Sendable {
    var stamp = 0
    var at = CGPoint.zero
    var nearness = 0.0
    var press = 0.0
    var tilt = CGVector.zero
    var columns = 0
    var rows = 0
    var values: [Float] = [0, 0]
    var flow = 0.0

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.stamp == rhs.stamp && lhs.at == rhs.at && lhs.nearness == rhs.nearness && lhs.press == rhs.press && lhs.flow == rhs.flow
    }
}

extension SpotSkinPose {
    func flowing(_ flow: Double) -> Self {
        var pose = self
        pose.flow = flow
        return pose
    }

    init(_ touch: SkinTouch, stamp: Int) {
        self.init(
            stamp: stamp, at: touch.at, nearness: touch.nearness, press: touch.press, tilt: touch.tilt,
            columns: touch.field.columns, rows: touch.field.rows, values: touch.field.values
        )
    }
}
