import Foundation

@MainActor
public final class RecordingDesk {
    private typealias Stop = Task<ScreenRecording, Never>

    private enum State {
        case idle
        case recording(any RunningRecording)
        case stopping(any RunningRecording, Stop)
        case ended(ScreenRecording, Stop)

        var stop: Stop? {
            switch self {
            case .idle, .recording: nil
            case .stopping(_, let stop), .ended(_, let stop): stop
            }
        }
    }

    private var state = State.idle

    public init() {}

    public var isBusy: Bool {
        if case .idle = state { false } else { true }
    }

    public var status: ScreenRecording? {
        switch state {
        case .idle: nil
        case .recording(let running), .stopping(let running, _): running.status
        case .ended(let recording, _): recording
        }
    }

    public func start(_ begin: () async throws -> any RunningRecording) async throws {
        if case .stopping(_, let stop) = state { await settle(stop) }
        if case .recording(let running) = state {
            let file = running.status.file
            let name = file == ScreenRecording.stream ? "stdout" : URL(fileURLWithPath: file).lastPathComponent
            throw SpotError.fault("Openspot is already recording to \(name). Run `openspot screen record stop` first.")
        }
        state = .idle
        let running = try await begin()
        state = .recording(running)
        running.watch { [weak self, weak running] fault in
            guard let self, let running, case .recording(let current) = state, current === running else { return }
            stop(running) { $0.ended(by: fault) }
        }
    }

    public func stop() async throws -> ScreenRecording {
        if case .recording(let running) = state { stop(running) { $0 } }
        guard let stop = state.stop else {
            throw SpotError.fault("Openspot is not recording. Start a recording with `openspot screen record start`.")
        }
        let recording = await stop.value
        if state.stop == stop { state = .idle }
        return recording
    }

    private func stop(_ running: any RunningRecording, _ outcome: @escaping (ScreenRecording) -> ScreenRecording) {
        let stop = Stop { outcome(await running.finish()) }
        state = .stopping(running, stop)
        Task { await settle(stop) }
    }

    private func settle(_ stop: Stop) async {
        let recording = await stop.value
        if case .stopping(_, let current) = state, current == stop { state = .ended(recording, stop) }
    }
}
