import Foundation

public struct Capability: Sendable {
    public enum Failure: LocalizedError, Equatable {
        case notStarted(name: String, cause: String, fix: String)
        case noAnswer(name: String)
        case noAnswerInTime(name: String, seconds: TimeInterval)
        case tooLarge(name: String)

        public var errorDescription: String? {
            switch self {
            case .notStarted(let name, let cause, let fix): "openspot could not start its \(name) helper: \(cause). \(fix)"
            case .noAnswer(let name): "The \(name) helper of openspot ended before it answered. Run the call again."
            case .noAnswerInTime(let name, let seconds): "The \(name) helper of openspot did not answer in \(seconds.formatted()) seconds. Run the call again."
            case .tooLarge(let name): "The \(name) helper of openspot sent an answer over \(Capability.messageLimit >> 20) MB, so openspot dropped it. Run the call again."
            }
        }
    }

    private static let startLimit: TimeInterval = 10
    private static let retryPause: TimeInterval = 0.01
    private static let queueLength: Int32 = 64
    private static let stalledCallerSeconds: TimeInterval = 5
    static let messageLimit = 64 << 20

    public let name: String
    private let folder: URL
    private let idle: TimeInterval
    private let limit: TimeInterval

    public init(name: String, folder: URL = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true), idle: TimeInterval = 30, limit: TimeInterval = 30) {
        self.name = name
        self.folder = folder
        self.idle = idle
        self.limit = limit
    }

    private var socketPath: String { folder.appendingPathComponent("openspot-\(name).socket").path }
    private var lockPath: String { folder.appendingPathComponent("openspot-\(name).lock").path }
    private var folderFix: String { "Make sure that you can write to \(folder.path), then run the call again." }

    public func call(_ request: Data, handing handed: FileHandle? = nil) throws -> Data {
        signal(SIGPIPE, SIG_IGN)
        let connection = try reach()
        defer { connection.close() }
        guard connection.send(request, handing: handed?.fileDescriptor) else { throw Failure.noAnswer(name: name) }
        switch connection.receive().received {
        case .message(let answer): return answer
        case .tooLarge: throw Failure.tooLarge(name: name)
        case .late: throw Failure.noAnswerInTime(name: name, seconds: limit)
        case .ended: throw Failure.noAnswer(name: name)
        }
    }

    public func serve(
        isBusy: @escaping @Sendable () async -> Bool = { false },
        runMain: () -> Never = dispatchMain,
        _ answer: @escaping @Sendable (Data) async -> Data
    ) -> Never {
        serve(isBusy: isBusy, runMain: runMain, handed: { request, _ in await answer(request) })
    }

    public func serve(
        isBusy: @escaping @Sendable () async -> Bool = { false },
        runMain: () -> Never = dispatchMain,
        handed answer: @escaping @Sendable (Data, FileHandle?) async -> Data
    ) -> Never {
        signal(SIGPIPE, SIG_IGN)
        signal(SIGHUP, SIG_IGN)
        let listener = listen()
        let empty = open("/dev/null", O_WRONLY)
        if empty >= 0 { dup2(empty, STDERR_FILENO) }
        Task.detached {
            while true {
                if Self.isReady(listener, seconds: idle) {
                    await Self.answerNext(on: listener, with: answer)
                } else if await !isBusy() {
                    break
                }
            }
            unlink(socketPath)
            while Self.isReady(listener, seconds: 0) {
                await Self.answerNext(on: listener, with: answer)
            }
            exit(0)
        }
        runMain()
    }

    private func reach() throws -> Connection {
        guard Connection.address(of: socketPath) != nil else {
            throw Failure.notStarted(name: name, cause: "the path \(socketPath) is too long for a socket", fix: "Use a shorter folder.")
        }
        let deadline = Date().addingTimeInterval(Self.startLimit)
        let ended = DispatchSemaphore(value: 0)
        var helper: (process: Process, errors: Pipe)?
        while Date() < deadline {
            if let connection = Connection(path: socketPath, limit: limit) { return connection }
            guard let running = helper else {
                helper = try start(signalling: ended)
                continue
            }
            guard ended.wait(timeout: .now() + Self.retryPause) == .success else { continue }
            guard running.process.terminationStatus == 0 else { throw failedStart(of: running.process, errors: running.errors) }
            helper = nil
            Thread.sleep(forTimeInterval: Self.retryPause)
        }
        throw Failure.notStarted(name: name, cause: "it did not answer in \(Int(Self.startLimit)) seconds", fix: "Run the call again.")
    }

    private func start(signalling ended: DispatchSemaphore) throws -> (process: Process, errors: Pipe) {
        let process = Process()
        let errors = Pipe()
        process.executableURL = Bundle.main.executableURL
        process.arguments = ["helper", name]
        process.currentDirectoryURL = URL(fileURLWithPath: "/")
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errors
        process.terminationHandler = { _ in ended.signal() }
        do {
            try process.run()
        } catch {
            throw Failure.notStarted(name: name, cause: error.localizedDescription, fix: "Open the command from the Openspot app that you installed.")
        }
        return (process, errors)
    }

    private func failedStart(of process: Process, errors: Pipe) -> Failure {
        let said = String(decoding: errors.fileHandleForReading.availableData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return .notStarted(name: name, cause: said.isEmpty ? "it exited with code \(process.terminationStatus)" : said, fix: folderFix)
    }

    private func listen() -> Int32 {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            quit("cannot create \(folder.path): \(error.localizedDescription)")
        }
        umask(0o077)
        let lock = open(lockPath, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard lock >= 0 else {
            let cause = String(cString: strerror(errno))
            quit("cannot open \(lockPath): \(cause)")
        }
        guard flock(lock, LOCK_EX | LOCK_NB) == 0 else { exit(0) }
        unlink(socketPath)
        guard let address = Connection.address(of: socketPath) else { quit("the path \(socketPath) is too long for a socket") }
        let listener = socket(AF_UNIX, SOCK_STREAM, 0)
        let bound = withUnsafePointer(to: address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(listener, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard listener >= 0, bound == 0, Darwin.listen(listener, Self.queueLength) == 0 else {
            let cause = String(cString: strerror(errno))
            quit("cannot listen on \(socketPath): \(cause)")
        }
        return listener
    }

    private func quit(_ message: String) -> Never {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
        exit(1)
    }

    private static func isReady(_ listener: Int32, seconds: TimeInterval) -> Bool {
        var request = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
        while true {
            let count = poll(&request, 1, Int32(seconds * 1000))
            if count >= 0 { return count > 0 }
            if errno != EINTR { return false }
        }
    }

    private static func answerNext(on listener: Int32, with answer: @Sendable (Data, FileHandle?) async -> Data) async {
        let descriptor = accept(listener, nil, nil)
        guard descriptor >= 0 else { return }
        let connection = Connection(descriptor: descriptor, limit: stalledCallerSeconds)
        defer { connection.close() }
        let (received, handed) = connection.receive()
        guard case .message(let request) = received else { return }
        _ = connection.send(await answer(request, handed))
    }
}

private struct Connection: Sendable {
    enum Received {
        case message(Data)
        case tooLarge
        case late
        case ended
    }

    private static let chunk = 65_536

    private let descriptor: Int32

    static func address(of path: String) -> sockaddr_un? {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: address.sun_path) else { return nil }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        return address
    }

    init?(path: String, limit: TimeInterval) {
        guard let address = Self.address(of: path) else { return nil }
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { return nil }
        let result = withUnsafePointer(to: address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard result == 0 else {
            Darwin.close(descriptor)
            return nil
        }
        self.init(descriptor: descriptor, limit: limit)
    }

    init(descriptor: Int32, limit: TimeInterval) {
        self.descriptor = descriptor
        let seconds = Int(limit)
        var time = timeval(tv_sec: seconds, tv_usec: Int32((limit - Double(seconds)) * 1_000_000))
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &time, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(descriptor, SOL_SOCKET, SO_SNDTIMEO, &time, socklen_t(MemoryLayout<timeval>.size))
    }

    func close() {
        Darwin.close(descriptor)
    }

    func send(_ message: Data, handing handed: Int32? = nil) -> Bool {
        var length = UInt64(message.count).littleEndian
        let head = withUnsafeBytes(of: &length) { Array($0) }
        var sent = 0
        if let handed {
            sent = SocketRights.send(head, descriptors: [handed], on: descriptor)
            guard sent > 0 else { return false }
        }
        return head[sent...].withUnsafeBytes { write($0) } && message.withUnsafeBytes { write($0) }
    }

    func receive() -> (received: Received, handed: FileHandle?) {
        var first = [UInt8](repeating: 0, count: MemoryLayout<UInt64>.size)
        var (count, descriptors) = SocketRights.receive(on: descriptor, into: &first)
        while count < 0, errno == EINTR { (count, descriptors) = SocketRights.receive(on: descriptor, into: &first) }
        let isLate = count < 0 && errno == EAGAIN
        let handed = descriptors.first.map { FileHandle(fileDescriptor: $0, closeOnDealloc: true) }
        descriptors.dropFirst().forEach { Darwin.close($0) }
        guard count > 0 else { return (isLate ? .late : .ended, handed) }
        let rest = read(count: first.count - count)
        guard case .message(let tail) = rest else { return (rest, handed) }
        let length = (Array(first[..<count]) + Array(tail)).reduce(UInt64(0)) { ($0 >> 8) | (UInt64($1) << 56) }
        guard length <= UInt64(Capability.messageLimit) else { return (.tooLarge, handed) }
        return (read(count: Int(length)), handed)
    }

    private func write(_ bytes: UnsafeRawBufferPointer) -> Bool {
        var offset = 0
        while offset < bytes.count {
            let count = Darwin.write(descriptor, bytes.baseAddress! + offset, bytes.count - offset)
            if count > 0 {
                offset += count
            } else if errno != EINTR {
                return false
            }
        }
        return true
    }

    private func read(count: Int) -> Received {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: Self.chunk)
        while data.count < count {
            let got = Darwin.read(descriptor, &buffer, min(Self.chunk, count - data.count))
            if got > 0 {
                data.append(contentsOf: buffer[..<got])
            } else if got < 0, errno == EAGAIN {
                return .late
            } else if got == 0 || errno != EINTR {
                return .ended
            }
        }
        return .message(data)
    }
}
