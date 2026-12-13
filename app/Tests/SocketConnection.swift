import XCTest
@testable import OpenspotCore

final class SocketConnection {
    let descriptor: Int32
    let isConnected: Bool
    private var buffer = Data()
    private var output: Int32 = -1
    private var errors: Int32 = -1
    private var input: Int32 = -1
    private(set) var printed = Data()
    private(set) var outputEnd: Int32 = -1
    private var said = Data()
    private let waitLimit: Int32 = 10_000

    init(path: String, mustConnect: Bool = true) {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        let descriptor = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        self.descriptor = descriptor
        var time = timeval(tv_sec: 10, tv_usec: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &time, socklen_t(MemoryLayout<timeval>.size))
        let connected = withUnsafePointer(to: address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        isConnected = connected == 0
        if mustConnect { XCTAssertEqual(connected, 0) }
    }

    func send(_ object: [String: Any], input given: [String]? = nil, bytes: Data? = nil, holdsInput: Bool = false, readsOutput: Bool = true, keepsOutputEnd: Bool = false) throws {
        let line = Array(try JSONSerialization.data(withJSONObject: object)) + [UInt8(ascii: "\n")]
        var stdin: [Int32] = [-1, -1]
        if given != nil || bytes != nil || holdsInput {
            XCTAssertEqual(pipe(&stdin), 0)
        } else {
            stdin[0] = open("/dev/null", O_RDONLY)
        }
        var stdout: [Int32] = [-1, -1]
        var stderr: [Int32] = [-1, -1]
        XCTAssertEqual(pipe(&stdout), 0)
        XCTAssertEqual(pipe(&stderr), 0)
        output = stdout[0]
        errors = stderr[0]
        if keepsOutputEnd { outputEnd = dup(stdout[1]) }
        if !readsOutput {
            Darwin.close(output)
            output = -1
        }
        let sent = SocketRights.send(line, descriptors: [stdin[0], stdout[1], stderr[1]], on: descriptor)
        XCTAssertGreaterThan(sent, 0)
        if sent > 0, sent < line.count {
            XCTAssertEqual(write(descriptor, Array(line[sent...]), line.count - sent), line.count - sent)
        }
        [stdin[0], stdout[1], stderr[1]].forEach { Darwin.close($0) }
        guard stdin[1] >= 0 else { return }
        _ = fcntl(stdin[1], F_SETNOSIGPIPE, 1)
        if holdsInput {
            input = stdin[1]
            return
        }
        let text = Array(bytes ?? Data((given ?? []).joined().utf8))
        let writer = stdin[1]
        DispatchQueue.global().async {
            var offset = 0
            while offset < text.count {
                let count = text.withUnsafeBytes { write(writer, $0.baseAddress! + offset, text.count - offset) }
                guard count > 0 else { break }
                offset += count
            }
            Darwin.close(writer)
        }
    }

    func send(line: String) {
        let bytes = Array((line + "\n").utf8)
        XCTAssertEqual(write(descriptor, bytes, bytes.count), bytes.count)
    }

    func next() throws -> [String: Any]? {
        var chunk = [UInt8](repeating: 0, count: 4096)
        while !buffer.contains(UInt8(ascii: "\n")) {
            var watched = [pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0), pollfd(fd: output, events: Int16(POLLIN), revents: 0), pollfd(fd: errors, events: Int16(POLLIN), revents: 0)]
            guard poll(&watched, 3, waitLimit) > 0 else { return nil }
            if watched[1].revents != 0 { drain(&output, into: &printed) }
            if watched[2].revents != 0 { drain(&errors, into: &said) }
            guard watched[0].revents != 0 else { continue }
            let count = read(descriptor, &chunk, chunk.count)
            guard count > 0 else { return nil }
            buffer.append(contentsOf: chunk[..<count])
        }
        let end = buffer.firstIndex(of: UInt8(ascii: "\n"))!
        let line = buffer[buffer.startIndex..<end]
        buffer = Data(buffer[(end + 1)...])
        return try XCTUnwrap(JSONSerialization.jsonObject(with: line) as? [String: Any])
    }

    func take(_ count: Int) {
        var watched = pollfd(fd: output, events: Int16(POLLIN), revents: 0)
        guard poll(&watched, 1, waitLimit) > 0 else { return }
        var chunk = [UInt8](repeating: 0, count: count)
        let taken = read(output, &chunk, count)
        if taken > 0 { printed.append(contentsOf: chunk[..<taken]) }
    }

    func hasEnded() -> Bool {
        while output >= 0 || errors >= 0 {
            var watched = [pollfd(fd: output, events: Int16(POLLIN), revents: 0), pollfd(fd: errors, events: Int16(POLLIN), revents: 0)]
            guard poll(&watched, 2, 0) > 0 else { return false }
            if watched[0].revents != 0 { drain(&output, into: &printed) }
            if watched[1].revents != 0 { drain(&errors, into: &said) }
        }
        return true
    }

    func isInputClosed() -> Bool {
        var byte: UInt8 = 0
        return write(input, &byte, 1) < 0 && errno == EPIPE
    }

    private func drain(_ stream: inout Int32, into kept: inout Data) {
        var chunk = [UInt8](repeating: 0, count: 65_536)
        let count = read(stream, &chunk, chunk.count)
        if count > 0 { return kept.append(contentsOf: chunk[..<count]) }
        Darwin.close(stream)
        stream = -1
    }

    private func finish() {
        while output >= 0 || errors >= 0 {
            var watched = [pollfd(fd: output, events: Int16(POLLIN), revents: 0), pollfd(fd: errors, events: Int16(POLLIN), revents: 0)]
            guard poll(&watched, 2, waitLimit) > 0 else { return }
            if watched[0].revents != 0 { drain(&output, into: &printed) }
            if watched[1].revents != 0 { drain(&errors, into: &said) }
        }
    }

    func close() {
        [descriptor, output, errors, input, outputEnd].filter { $0 >= 0 }.forEach { Darwin.close($0) }
        output = -1
        errors = -1
        input = -1
        outputEnd = -1
    }

    struct Exchange {
        var output = Data()
        var stdout = ""
        var stderr = ""
        var reply: [String: Any] = [:]

        var code: Int? {
            (reply["result"] as? [String: Any])?["code"] as? Int
        }
    }

    func exchange() throws -> Exchange {
        guard let reply = try next() else {
            XCTFail("the stream ended with no reply")
            return Exchange()
        }
        finish()
        return Exchange(output: printed, stdout: String(decoding: printed, as: UTF8.self), stderr: String(decoding: said, as: UTF8.self), reply: reply)
    }
}
