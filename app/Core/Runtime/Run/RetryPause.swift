import Foundation

struct RetryPause: Sendable {
    let first: TimeInterval
    let longest: TimeInterval
    private var next: TimeInterval

    init(first: TimeInterval = 1, longest: TimeInterval) {
        self.first = first
        self.longest = longest
        next = first
    }

    mutating func reset() {
        next = first
    }

    @MainActor mutating func wait(_ clock: RunClock) async {
        let pause = next
        next = min(next * 2, longest)
        try? await clock.sleep(.seconds(pause), .seconds(pause / 4))
    }
}
