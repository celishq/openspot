import Foundation
import OpenspotCore

@MainActor
final class SpotSkinFlowClock {
    static let shared = SpotSkinFlowClock()
    private var last: Date?
    private var now = 0.0

    func phase(at date: Date, flow: Double) -> Double {
        guard last.map({ date > $0 }) ?? true else { return now }
        if let last {
            let step = min(date.timeIntervalSince(last), MotionTokens.skinFlowStep * 4)
            now = (now + step * flow).truncatingRemainder(dividingBy: MotionTokens.skinFlowWrap)
        }
        last = date
        return now
    }
}
