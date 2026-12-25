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

    func goBack(leaving last: () -> HubStop, where isListed: (HubStop) -> Bool) -> HubStop? {
        guard let next = pop(&back, where: isListed) else { return nil }
        forward.append(last())
        return next
    }

    func goForward(leaving last: () -> HubStop, where isListed: (HubStop) -> Bool) -> HubStop? {
        guard let next = pop(&forward, where: isListed) else { return nil }
        back.append(last())
        return next
    }

    func land(at stop: HubStop) {
        here = stop
    }

    func settle(where isListed: (HubStop) -> Bool) {
        let goesBack = back.contains { isListed($0) && isElsewhere($0) }
        let goesForward = forward.contains { isListed($0) && isElsewhere($0) }
        if canGoBack != goesBack { canGoBack = goesBack }
        if canGoForward != goesForward { canGoForward = goesForward }
    }

    private func pop(_ stops: inout [HubStop], where isListed: (HubStop) -> Bool) -> HubStop? {
        guard let place = stops.lastIndex(where: { isListed($0) && isElsewhere($0) }) else { return nil }
        defer { stops.removeSubrange(place...) }
        return stops[place]
    }

    private func isElsewhere(_ stop: HubStop) -> Bool {
        here?.isSame(as: stop) != true
    }
}
