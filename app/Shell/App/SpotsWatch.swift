import CoreServices
import Foundation
import OpenspotCore

@MainActor
final class SpotsWatch {
    private static let settle: CFTimeInterval = 0.3

    private var stream: FSEventStreamRef?
    nonisolated private let onChange: @MainActor @Sendable (SpotsChange) -> Void
    nonisolated private let paths: SpotsWatchPaths

    init(folder: URL, config: URL, onChange: @escaping @MainActor @Sendable (SpotsChange) -> Void) {
        self.onChange = onChange
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        paths = SpotsWatchPaths(folder: folder, config: config)
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, _, paths, _, _ in
            guard let info else { return }
            let watch = Unmanaged<SpotsWatch>.fromOpaque(info).takeUnretainedValue()
            let change = watch.paths.change(in: (Unmanaged<CFArray>.fromOpaque(paths).takeUnretainedValue() as? [String]) ?? [])
            guard !change.isEmpty else { return }
            let onChange = watch.onChange
            DispatchQueue.main.async { onChange(change) }
        }
        let flags = UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes)
        guard let stream = FSEventStreamCreate(nil, callback, &context, paths.roots as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), Self.settle, flags) else { return }
        FSEventStreamSetDispatchQueue(stream, .global(qos: .utility))
        FSEventStreamStart(stream)
        self.stream = stream
    }

    nonisolated deinit {}

    func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }
}
