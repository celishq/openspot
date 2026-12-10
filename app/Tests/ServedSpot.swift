import Foundation
@testable import OpenspotCore

final class ServedSpot: @unchecked Sendable {
    let process: ScriptProcess
    let frames: SpotFrames
    private let pipe: String
    private let queue = DispatchQueue(label: "served-spot")
    private var writer: FileHandle?
    private var isClosed = false

    init(program: URL, name: String, first: String = "show", input: String? = nil, home: URL, variables: [String: String] = [:], tools: URL? = nil) throws {
        let bin = home.appendingPathComponent("served-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        pipe = bin.appendingPathComponent("calls").path
        guard mkfifo(pipe, 0o600) == 0 else { throw CocoaError(.fileWriteUnknown) }
        let rest = "\((tools ?? home.appendingPathComponent("tools")).path):/usr/bin:/bin"
        try "#!/bin/sh\nif [ \"$1\" = calls ]; then printf 'serve=1.0\\n\\n'; exec /bin/cat '\(pipe)'; fi\nPATH='\(rest)'\nexec openspot \"$@\"\n".writeScript(to: bin.appendingPathComponent("openspot"))
        var given = variables
        given["OPENSPOT_ID"] = given["OPENSPOT_ID"] ?? name
        process = ScriptProcess(url: program, name: name, arguments: [first], mode: .once(input: input), variables: given, base: ["PATH": "\(bin.path):\(rest)", "HOME": home.path, "OPENSPOT_SH": ProcessInfo.processInfo.environment["OPENSPOT_SH"] ?? ""])
        frames = SpotFrames(process.start())
        queue.async { [self, pipe] in
            let handle = FileHandle(forWritingAtPath: pipe)
            if isClosed { try? handle?.close() } else { writer = handle }
        }
    }

    var all: [String] {
        frames.all
    }

    var ended: Bool {
        frames.ended
    }

    var ends: [String] {
        frames.ends.filter { $0 != "0" }
    }

    func send(text: String) {
        queue.async { [self] in writer?.write(Data(text.utf8)) }
    }

    func end() {
        isClosed = true
        let reader = open(pipe, O_RDONLY | O_NONBLOCK)
        queue.async { [self] in
            try? writer?.close()
            writer = nil
            if reader >= 0 { close(reader) }
        }
    }

    func stop() {
        end()
        process.stop()
    }
}
