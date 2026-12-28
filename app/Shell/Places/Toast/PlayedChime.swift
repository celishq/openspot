import AppKit
import OpenspotCore

@MainActor
final class PlayedChime {
    private var load: Task<Void, Never>?
    private var sound: NSSound?

    init(_ chime: Chime) {
        load = Task { [weak self] in
            let data = await Self.read(chime.sound)
            guard !Task.isCancelled, let self, let sound = data.lazy.compactMap({ NSSound(data: $0) }).first else { return }
            sound.loops = chime.repeats == .untilClicked
            self.sound = sound
            sound.play()
        }
    }

    func stop() {
        load?.cancel()
        sound?.stop()
    }

    @concurrent
    private nonisolated static func read(_ sound: Sound) async -> [Data] {
        [sound, .standard].compactMap(\.file).compactMap { try? Data(contentsOf: $0, options: .mappedIfSafe) }
    }
}
