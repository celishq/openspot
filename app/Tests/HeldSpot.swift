import XCTest
@testable import OpenspotCore

@MainActor
final class HeldSpot {
    let program: URL
    private let folder: URL
    private let runs: () -> SpotRuns
    private var taken: Set<String> = []
    private var known: [Call] = []
    private var inputs: [UUID: (pid: Int32, handle: FileHandle)] = [:]
    private static let longest = 300

    init(program: URL, runs: @escaping () -> SpotRuns) throws {
        self.program = program
        self.runs = runs
        folder = program.deletingLastPathComponent().appendingPathComponent("held", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try """
        #!/bin/sh
        d='\(folder.path)'
        mkfifo "$d/$$.in"
        echo "$$ $OPENSPOT_LINK" >> "$d/sent"
        /usr/bin/perl -e 'alarm \(Self.longest); exec @ARGV' /bin/cat "$d/$$.in"
        [ -f "$d/$$.errors" ] && /bin/cat "$d/$$.errors" >&2
        exit $(/bin/cat "$d/$$.code" 2>/dev/null || echo 0)
        """.writeScript(to: program)
    }

    var sent: [Call] {
        take()
        return known.sorted { $0.order < $1.order }
    }

    func call(_ index: Int, file: StaticString = #filePath, line: UInt = #line) async throws -> Call {
        try await XCTestCase.wait("call \(index)", until: { self.sent.count > index }, file: file, line: line)
        let calls = sent
        guard calls.count > index else { throw SpotError.failed(1, "no call \(index)") }
        return calls[index]
    }

    func frame(_ text: String, of call: Call) {
        guard let handle = inputs[call.id]?.handle else { return }
        let bytes = Array((text.hasSuffix("\n") ? text + "---\n" : text + "\n---\n").utf8)
        _ = bytes.withUnsafeBytes { Darwin.write(handle.fileDescriptor, $0.baseAddress, $0.count) }
    }

    func end(_ call: Call, code: Int32 = 0, errors: String = "") {
        guard let (pid, handle) = inputs.removeValue(forKey: call.id) else { return }
        if !errors.isEmpty { try? errors.write(to: folder.appendingPathComponent("\(pid).errors"), atomically: true, encoding: .utf8) }
        if code != 0 { try? String(code).write(to: folder.appendingPathComponent("\(pid).code"), atomically: true, encoding: .utf8) }
        try? handle.close()
    }

    func endAll() {
        for call in sent { end(call) }
        for pid in pids { kill(-pid, SIGKILL) }
    }

    var live: [Int32] {
        pids.filter { kill(-$0, 0) == 0 }
    }

    private var pids: [Int32] {
        let text = (try? String(contentsOf: folder.appendingPathComponent("sent"), encoding: .utf8)) ?? ""
        return text.split(separator: "\n").compactMap { $0.split(separator: " ").first.flatMap { Int32($0) } }
    }

    func arguments() -> [[String]] {
        sent.map { [$0.handler] + (SpotRun.item(of: $0.message).map { [$0] } ?? []) }
    }

    private func take() {
        let text = (try? String(contentsOf: folder.appendingPathComponent("sent"), encoding: .utf8)) ?? ""
        for line in text.split(separator: "\n").map(String.init) where !taken.contains(line) {
            let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
            guard parts.count == 2, let pid = Int32(parts[0]), let call = runs().links.link(parts[1], peer: pid)?.call else { continue }
            let descriptor = open(folder.appendingPathComponent("\(pid).in").path, O_WRONLY | O_NONBLOCK | O_CLOEXEC)
            guard descriptor >= 0 else { continue }
            taken.insert(line)
            known.append(call)
            inputs[call.id] = (pid, FileHandle(fileDescriptor: descriptor, closeOnDealloc: true))
        }
    }
}
