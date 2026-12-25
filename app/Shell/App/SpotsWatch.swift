import CoreServices
import Foundation
import OpenspotCore

@MainActor
final class SpotsWatch {
    private static let settle: CFTimeInterval = 0.3

    private var stream: FSEventStreamRef?
    nonisolated private let onChange: @MainActor @Sendable () -> Void
    nonisolated private let onFiles: @MainActor @Sendable (Set<String>) -> Void
    nonisolated private let paths: SpotsWatchPaths

    init(folder: URL, config: URL, onChange: @escaping @MainActor @Sendable () -> Void, onFiles: @escaping @MainActor @Sendable (Set<String>) -> Void) {
        self.onChange = onChange
        self.onFiles = onFiles
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        paths = SpotsWatchPaths(folder: folder, config: config)
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, _, paths, _, _ in
            guard let info else { return }
            let watch = Unmanaged<SpotsWatch>.fromOpaque(info).takeUnretainedValue()
            let changed = (Unmanaged<CFArray>.fromOpaque(paths).takeUnretainedValue() as? [String]) ?? []
            let spots = watch.paths.changedSpots(in: changed)
            let onFiles = watch.onFiles
            if !spots.isEmpty { DispatchQueue.main.async { onFiles(spots) } }
            guard changed.contains(where: watch.paths.reports) else { return }
            let onChange = watch.onChange
            DispatchQueue.main.async { onChange() }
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
