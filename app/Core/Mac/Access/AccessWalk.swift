import Foundation

struct AccessWalk {
    enum Press: Equatable {
        case ask(MacAccess)
        case restart
    }

    private(set) var grant: AccessGrant?
    private var asked: Set<MacAccess> = []
    private var restarted: Set<MacAccess> = []
    private var drag: MacAccess?

    var kept: [String]? {
        grant?.step?.ask == .restart ? grant?.kept : nil
    }

    func dragged(inSettings: Bool) -> MacAccess? {
        inSettings && grant?.step == drag ? drag : nil
    }

    mutating func recall(_ grant: AccessGrant) {
        restarted = grant.restarted
    }

    mutating func begin(_ next: AccessGrant, inWindow: Bool) {
        var next = next
        next.remember(asked: asked, restarted: restarted)
        next.inWindow = next.inWindow || grant?.inWindow == true || inWindow
        grant = next.step == nil ? nil : next
    }

    mutating func allow() -> Press? {
        guard let step = grant?.step else { return nil }
        guard step.ask == .restart, asked.contains(step) else {
            drag = step.takesDrop ? step : nil
            return .ask(step)
        }
        restarted.insert(step)
        grant?.remember(asked: asked, restarted: restarted)
        return .restart
    }

    mutating func ask() {
        guard let step = grant?.step, step.ask == .restart else { return }
        asked.insert(step)
        grant?.remember(asked: asked, restarted: restarted)
    }

    mutating func take(_ statuses: [MacAccess: AccessStatus]) -> Bool {
        guard var next = grant else { return false }
        next.take(statuses)
        restarted.subtract(next.done)
        guard next != grant else { return false }
        grant = next
        return true
    }

    mutating func end() {
        grant = nil
        drag = nil
    }
}
