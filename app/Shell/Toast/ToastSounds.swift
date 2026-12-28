import AppKit
import OpenspotCore

@MainActor
final class ToastSounds: ToastVoice {
    private var loads: [ToastID: Task<Void, Never>] = [:]
    private var playing: [ToastID: NSSound] = [:]

    func play(_ chime: Chime, of toast: ToastID) {
        stop(toast)
        loads[toast] = Task { [weak self] in
            let data = await Self.read(chime.sound)
            guard !Task.isCancelled, let self else { return }
            loads[toast] = nil
            guard let sound = data.lazy.compactMap({ NSSound(data: $0) }).first else { return }
            sound.loops = chime.repeats == .untilClicked
            playing[toast] = sound
            sound.play()
        }
    }

    func stop(_ toast: ToastID) {
        loads.removeValue(forKey: toast)?.cancel()
        playing.removeValue(forKey: toast)?.stop()
    }

    @concurrent
    private nonisolated static func read(_ sound: Sound) async -> [Data] {
        [sound, .standard].compactMap(\.file).compactMap { try? Data(contentsOf: $0, options: .mappedIfSafe) }
    }
}
