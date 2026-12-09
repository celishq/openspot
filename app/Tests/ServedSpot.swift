import Foundation
@testable import OpenspotCore

final class ServedSpot: @unchecked Sendable {
    private let process: ScriptProcess
    private let folder: URL
    private let lock = NSLock()
    private var words: FileHandle?

    init(url: URL, name: String, folder: URL, variables: [String: String], base: [String: String]) throws {
        self.folder = folder
        let tools = folder.appendingPathComponent("calls-tools")
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        mkfifo(folder.appendingPathComponent("words").path, 0o600)
        try """
        #!/bin/sh
        [ "$1" = calls ] && { echo; exec /bin/cat '\(folder.appendingPathComponent("words").path)'; }
        PATH=${PATH#*:} exec openspot "$@"
        """.writeScript(to: tools.appendingPathComponent("openspot"))
        var variables = variables
        variables["PATH"] = tools.path + ":" + (variables["PATH"] ?? base["PATH"] ?? "/usr/bin:/bin")
        process = ScriptProcess(url: url, name: name, variables: variables, base: base)
    }

    var isRunning: Bool {
        process.isRunning
    }

    func start() -> AsyncThrowingStream<String, Error> {
        process.start()
    }

    func send(text: String) {
        let handle = lock.withLock {
            if words == nil {
                let descriptor = open(folder.appendingPathComponent("words").path, O_RDWR)
                words = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
            }
            return words
        }
        handle?.write(Data(text.utf8))
    }

    func end() {
        if lock.withLock({ words == nil }) { send(text: "") }
        lock.withLock {
            try? words?.close()
            words = nil
        }
    }

    func stop() {
        end()
        process.stop()
    }
}
