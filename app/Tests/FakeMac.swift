import Foundation
@testable import OpenspotCore

final class FakeMac: MacEvents, @unchecked Sendable {
    var heard: (@MainActor (AppSignal) -> Void)?
    var count = 0
    var idleSeconds: TimeInterval = 0
    var lit: [MacDisplay] = []
    private(set) var allowed = 0
    private(set) var looks = 0
    private(set) var watches: [MacWatch] = []

    func listen(_ heard: @escaping @MainActor (AppSignal) -> Void) {
        self.heard = heard
    }

    func watch(_ watch: MacWatch) {
        watches.append(watch)
    }

    func readDisplays() -> [MacDisplay] {
        lit
    }

    func allowSleep() {
        allowed += 1
    }

    var clipboardCount: Int {
        looks += 1
        return count
    }

    var sample = LoadSample(busy: 0, total: 0, memory: 0)
    private(set) var samples = 0

    func measureLoad() -> LoadSample {
        samples += 1
        return sample
    }
}
