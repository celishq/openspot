import Foundation
import Observation

@MainActor
@Observable
public final class Requests {
    static let pause: TimeInterval = 0.5
    private static let leeway: Duration = .seconds(1)

    public private(set) var stack = RequestStack()
    @ObservationIgnored weak var surface: RequestSurface?
    @ObservationIgnored private var waits: [PanelRequest.ID: CheckedContinuation<RequestEnd, Never>] = [:]
    @ObservationIgnored private var seen = Date.distantPast
    @ObservationIgnored private let clock: RunClock

    init(clock: RunClock) {
        self.clock = clock
    }

    public var shown: PanelRequest? {
        stack.shown
    }

    public func wait(for request: PanelRequest) async -> RequestEnd {
        let expiry = Task { [weak self, clock] in
            try await clock.sleep(until: request.due, leeway: Self.leeway)
            self?.end(request.id, .expired)
        }
        defer { expiry.cancel() }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { waiting in
                guard !Task.isCancelled else { return waiting.resume(returning: .stopped) }
                var next = stack
                guard next.add(request) else { return waiting.resume(returning: .full) }
                waits[request.id] = waiting
                take(next)
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.end(request.id, .stopped) }
        }
    }

    func isWaiting(_ id: PanelRequest.ID) -> Bool {
        waits[id] != nil
    }

    func takesPress(on id: PanelRequest.ID) -> Bool {
        shown?.id == id && isWaiting(id) && clock.now().timeIntervalSince(seen) >= Self.pause
    }

    func see() {
        seen = clock.now()
    }

    func show(_ id: PanelRequest.ID) {
        var next = stack
        next.show(id)
        take(next)
    }

    func step(by steps: Int) {
        var next = stack
        next.step(by: steps)
        take(next)
    }

    func end(_ id: PanelRequest.ID, _ end: RequestEnd) {
        guard let waiting = waits.removeValue(forKey: id) else { return }
        waiting.resume(returning: end)
        surface?.requestEnded(id)
    }

    func dropEnded() {
        var next = stack
        next.remove(Set(next.requests.map(\.id).filter { !isWaiting($0) }))
        take(next)
    }

    private func take(_ next: RequestStack) {
        guard next != stack else { return }
        if next.shown?.id != shown?.id { see() }
        guard let surface else { return stack = next }
        surface.turnRequests { stack = next }
    }
}
