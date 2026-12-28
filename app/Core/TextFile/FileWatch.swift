import Foundation

@MainActor
final class FileWatch {
    static let settle: Duration = .milliseconds(100)
    private static let tries = 5

    private let place: TextFilePlace
    private let clock: RunClock
    private let onChange: () -> Void
    private var source: DispatchSourceFileSystemObject?
    private var pause: Task<Void, Never>?

    init(_ place: TextFilePlace, clock: RunClock, onChange: @escaping () -> Void) {
        self.place = place
        self.clock = clock
        self.onChange = onChange
        arm()
    }

    var isArmed: Bool {
        source != nil
    }

    func arm() {
        guard source == nil, let path = place.allowed() else { return }
        let descriptor = open(path, O_EVTONLY | O_NOFOLLOW)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .extend, .delete, .rename], queue: .main)
        source.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.changed() } }
        source.setCancelHandler { close(descriptor) }
        self.source = source
        source.resume()
    }

    func stop() {
        pause?.cancel()
        source?.cancel()
        source = nil
    }

    private func changed() {
        let isGone = source?.data.isDisjoint(with: [.delete, .rename]) == false
        if isGone {
            source?.cancel()
            source = nil
        }
        guard pause == nil else { return }
        pause = Task { [weak self, sleep = clock.sleep] in
            for _ in 0..<Self.tries {
                try? await sleep(Self.settle, nil)
                guard !Task.isCancelled, let self else { return }
                arm()
                if isArmed { break }
            }
            guard let self else { return }
            pause = nil
            onChange()
        }
    }
}
