import Foundation

struct RunMeter {
    var inlineSends = 0
    var searchBuilds = 0
    private(set) var frameWaits = 0
    private(set) var frameWaitSends = 0
    private var frameDeadline: DispatchTime?

    mutating func countWait(until deadline: DispatchTime) {
        guard deadline != frameDeadline else { return }
        frameDeadline = deadline
        frameWaits += 1
        frameWaitSends = inlineSends
    }
}
