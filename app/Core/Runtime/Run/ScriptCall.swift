import Foundation
import Observation

@MainActor
@Observable
public final class ScriptCall: Identifiable {
    public enum End: Sendable {
        case ended
        case failed(Error)
        case stopped
    }

    public let id = UUID()
    public let handler: String
    public let started: Date
    public private(set) var status: CallStatus?
    public private(set) var isStopped = false
    @ObservationIgnored let key: String
    @ObservationIgnored var halt: () -> Void = {}
    @ObservationIgnored private(set) var heard = 0
    @ObservationIgnored public internal(set) var title = ""
    @ObservationIgnored public internal(set) var process: ScriptProcess?
    @ObservationIgnored private(set) var isEnded = false

    public let isAct: Bool

    init(handler: String, isAct: Bool, key: String, started: Date) {
        self.handler = handler
        self.isAct = isAct
        self.key = key
        self.started = started
    }

    nonisolated deinit {}

    func take(_ output: Frame) {
        heard += 1
        guard !output.isPicture else { return }
        let next = output.root.map(CallStatus.init)
        if next != status { status = next }
    }

    func stop() {
        guard !isStopped else { return }
        isStopped = true
        halt()
    }

    func end() {
        isEnded = true
    }
}
