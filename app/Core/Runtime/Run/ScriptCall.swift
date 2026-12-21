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
    @ObservationIgnored private(set) var isAsking: Bool
    @ObservationIgnored let key: String
    @ObservationIgnored var halt: () -> Void = {}
    @ObservationIgnored private(set) var heard = 0

    public let isAct: Bool

    init(handler: String, isAct: Bool, isAsking: Bool, key: String, started: Date) {
        self.handler = handler
        self.isAct = isAct
        self.isAsking = isAsking
        self.key = key
        self.started = started
    }

    nonisolated deinit {}

    func take(_ output: Frame) {
        heard += 1
        guard !output.isPicture, !output.isMark else { return }
        let next = output.root.map(CallStatus.init)
        if next != status { status = next }
    }

    func endAsk() {
        isAsking = false
    }

    func stop() {
        guard !isStopped else { return }
        isStopped = true
        isAsking = false
        halt()
    }
}
