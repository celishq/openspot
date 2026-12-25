import Foundation
import Observation

@MainActor
@Observable
public final class HubTrail {
    public private(set) var canGoBack = false
    public private(set) var canGoForward = false
    @ObservationIgnored private var back: [HubStop] = []
    @ObservationIgnored private(set) var here: HubStop?
    @ObservationIgnored private var forward: [HubStop] = []

    func start(at stop: HubStop) {
        back = []
        forward = []
        land(at: stop)
    }

    func record(_ next: HubStop, from last: HubStop) {
        if !last.isSame(as: next) {
            back.append(last)
            forward = []
        }
        land(at: next)
    }

    func goBack(leaving last: () -> HubStop) -> HubStop? {
        guard let next = back.popLast() else { return nil }
        forward.append(last())
        return next
    }

    func goForward(leaving last: () -> HubStop) -> HubStop? {
        guard let next = forward.popLast() else { return nil }
        back.append(last())
        return next
    }

    func land(at stop: HubStop) {
        here = stop
        if canGoBack == back.isEmpty { canGoBack = !back.isEmpty }
        if canGoForward == forward.isEmpty { canGoForward = !forward.isEmpty }
    }
}
