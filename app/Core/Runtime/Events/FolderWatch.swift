import Foundation

final class FolderWatch: @unchecked Sendable {
    private static let settle: TimeInterval = 0.3

    let folders: Set<String>
    private let clock: RunClock
    private let onChange: @Sendable (String) -> Void
    private let queue = DispatchQueue(label: "openspot.folder-watch", qos: .utility)
    private var sources: [String: DispatchSourceFileSystemObject] = [:]
    private var names: [String: Int] = [:]
    private var settling: Set<String> = []

    init(_ folders: Set<String>, clock: RunClock, onChange: @escaping @Sendable (String) -> Void) {
        self.folders = folders
        self.clock = clock
        self.onChange = onChange
    }

    func start() {
        queue.async { [self] in
            for folder in folders { watch(folder) }
        }
    }

    func ready() async {
        await withCheckedContinuation { waiting in queue.async { waiting.resume() } }
    }

    func stop() {
        queue.async { [self] in
            sources.values.forEach { $0.cancel() }
            sources = [:]
        }
    }

    private func watch(_ folder: String) {
        let descriptor = open(folder, O_EVTONLY | O_DIRECTORY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: .write, queue: queue)
        source.setEventHandler { [weak self] in self?.settle(folder) }
        source.setCancelHandler { close(descriptor) }
        sources[folder] = source
        source.resume()
        names[folder] = Self.readNames(in: folder)
    }

    private func settle(_ folder: String) {
        guard settling.insert(folder).inserted else { return }
        clock.after(Self.settle) { [weak self] in
            guard let self else { return }
            queue.async { [weak self] in self?.look(at: folder) }
        }
    }

    private func look(at folder: String) {
        settling.remove(folder)
        guard sources[folder] != nil else { return }
        let now = Self.readNames(in: folder)
        guard now != names[folder] else { return }
        names[folder] = now
        onChange(folder)
    }

    private static func readNames(in folder: String) -> Int {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        return Set(names.filter { !$0.hasPrefix(".") }).hashValue
    }
}
