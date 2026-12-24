import CryptoKit
import Foundation

public final class ScriptProcess: @unchecked Sendable {
    public enum Mode: Sendable {
        case once(input: String?)
        case stays

        var variables: [String: String] {
            if case .stays = self { return [CallWords.staysVariable: "1"] }
            return [:]
        }
    }

    private static let exitPause: TimeInterval = 1
    private static let errorsPause: TimeInterval = 0.5
    private static let forcePause: TimeInterval = 0.1

    private let url: URL
    private let name: String?
    private let arguments: [String]
    private let mode: Mode
    private let limit: TimeInterval?
    private let dataName: String?
    private let sandbox: Sandbox?
    private var sitePass: SiteProxy.Pass?
    private let variables: [String: String]
    private let withheld: Set<String>
    private let base: [String: String]?
    private let folder: URL?
    private let stopPause: TimeInterval
    private let clock: RunClock
    private let stopClock: RunClock
    private let input = Pipe()
    private let output = Pipe()
    private let errorOutput = Pipe()
    private let writes = DispatchQueue(label: "openspot.script")
    private let reading = DispatchQueue(label: "openspot.script.output")
    private var outputSource: (any DispatchSourceRead)?
    private var errorSource: (any DispatchSourceRead)?
    private var buffer = [UInt8](repeating: 0, count: 65_536)
    private var isAnswered = false
    private let errorsClosed = DispatchSemaphore(value: 0)
    private let lastErrors = LastLine()
    private let exit = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var continuation: AsyncThrowingStream<String, Error>.Continuation?
    private var hasFrame = false
    private var stopped = false
    private var ended = false
    private var lateKill: Int?
    private var limitEnd: Date?
    private var limitHolds = 0
    private var heldSince: Date?
    private var limitTurn = 0
    private var stops = 0
    private var id: pid_t = 0
    private var waitStatus: Int32?
    private var endTime: ProcessTime?
    private var exitWatch: DispatchSourceProcess?
    private var exitHandlers: [@Sendable (ProcessTime) -> Void] = []
    private var groupEndHandlers: [@Sendable () -> Void] = []
    private var jobHandlers: [@Sendable () -> Void] = []
    private var isInputClosed = false
    private var groupWatch: GroupWatch?
    private var isGroupGone = false
    private var startHandlers: [@Sendable (pid_t) -> Void] = []
    private let errorText: ErrorTail
    private let lateErrorText: ErrorTail
    private var lateHandlers: [@Sendable (String) -> Void] = []
    private var unended: String?
    private var reader = SheetFrames()
    var fix: @Sendable () -> URL? = { nil }
    var limitsSilence = false

    public init(url: URL, name: String? = nil, arguments: [String] = [], mode: Mode = .once(input: nil), limit: TimeInterval? = nil, stopPause: TimeInterval = 2, dataName: String? = nil, variables: [String: String] = [:], withheld: Set<String> = [], errorLimit: Int? = 64 * 1024, sandbox: Sandbox? = nil, base: [String: String]? = nil, folder: URL? = nil, clock: RunClock = RunClock(), stopClock: RunClock = RunClock()) {
        self.name = name
        self.clock = clock
        self.stopClock = stopClock
        self.base = base
        self.folder = folder
        self.sandbox = sandbox
        errorText = ErrorTail(limit: errorLimit)
        lateErrorText = ErrorTail(limit: errorLimit)
        self.dataName = dataName
        self.variables = variables
        self.withheld = withheld
        self.url = url
        self.arguments = arguments
        self.mode = mode
        self.limit = limit
        self.stopPause = stopPause
    }

    static let locale = "en_US.UTF-8"

    public static func environment(base: [String: String], app: String, dataName: String? = nil) -> [String: String] {
        let contents = URL(fileURLWithPath: app).deletingLastPathComponent().deletingLastPathComponent()
        let helpers = contents.appendingPathComponent("Helpers").path
        let config = SpotsFolder.config(environment: base, home: home(of: base))
        let data = dataFolder(config: config, dataName: dataName)
        try? FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        let path = SearchPath.adding(SearchPath.system, to: ([helpers] + [base["PATH"]].compactMap { $0 }).joined(separator: ":"))
        var environment = base.merging(["PATH": path, "LC_ALL": locale, "OPENSPOT_DATA": data.path, "OPENSPOT_CONFIG": config.path], uniquingKeysWith: { _, new in new })
        if let dataName {
            let temp = tempFolder(config: config, base: base, dataName: dataName)
            try? FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
            environment["TMPDIR"] = temp.path + "/"
        }
        let shell = contents.appendingPathComponent("Resources/openspot.sh").path
        if FileManager.default.fileExists(atPath: shell) { environment["OPENSPOT_SH"] = shell }
        return environment
    }

    static let tempPrefix = "openspot-"

    public static func tempFolder(base: [String: String], dataName: String) -> URL {
        tempFolder(config: SpotsFolder.config(environment: base, home: home(of: base)), base: base, dataName: dataName)
    }

    private static func tempFolder(config: URL, base: [String: String], dataName: String) -> URL {
        let room = SHA256.hash(data: Data(config.standardizedFileURL.path.utf8)).prefix(6).map { String(format: "%02x", $0) }.joined()
        let root = URL(fileURLWithPath: base["TMPDIR"] ?? NSTemporaryDirectory(), isDirectory: true).appendingPathComponent(tempPrefix + room, isDirectory: true)
        return root.appendingPathComponent(URL(fileURLWithPath: dataName).lastPathComponent, isDirectory: true)
    }

    static func dataFolder(base: [String: String], dataName: String?) -> URL {
        dataFolder(config: SpotsFolder.config(environment: base, home: home(of: base)), dataName: dataName)
    }

    private static func dataFolder(config: URL, dataName: String?) -> URL {
        var data = config.appendingPathComponent("data", isDirectory: true)
        if let dataName { data.appendPathComponent(URL(fileURLWithPath: dataName).lastPathComponent, isDirectory: true) }
        return data
    }

    private static func home(of base: [String: String]) -> URL {
        base["HOME"].map { URL(fileURLWithPath: $0, isDirectory: true) } ?? FileManager.default.homeDirectoryForCurrentUser
    }

    public static func output(url: URL, arguments: [String] = [], input: String? = nil, limit: TimeInterval? = nil, base: [String: String]? = nil) async throws -> String {
        var text = ""
        for try await frame in ScriptProcess(url: url, arguments: arguments, mode: .once(input: input), limit: limit, base: base).start() {
            text += frame
        }
        return text
    }

    public func start() -> AsyncThrowingStream<String, Error> {
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: String.self)
        lock.withLock { self.continuation = continuation }
        continuation.onTermination = { [self] reason in
            if case .cancelled = reason, case .once = mode { stop() }
        }
        DispatchQueue.global(qos: .userInitiated).async { [self] in launch() }
        return stream
    }

    private func launch() {
        var text: String?
        var hasInput = true
        if case .once(let given) = mode {
            text = given
            hasInput = given != nil
        }
        var environment = Self.environment(base: base ?? ProcessInfo.processInfo.environment, app: Bundle.main.executablePath ?? "", dataName: dataName).merging(variables) { _, new in new }.merging(mode.variables) { _, new in new }.filter { !withheld.contains($0.key) }
        var fenced = sandbox
        if let sites = sandbox?.sites, let pass = SiteProxy.shared.pass(for: sites) {
            lock.withLock { sitePass = pass }
            fenced?.proxy = pass.port
            environment.merge(pass.variables) { _, new in new }
            environment["NO_PROXY"] = nil
            environment["no_proxy"] = nil
        }
        environment["OPENSPOT_MAC_OPEN"] = fenced.map { SandboxDoor.opens(with: $0.uses) } == true ? environment["PATH"] : nil
        if fenced != nil, let shell = environment["OPENSPOT_SH"] {
            let tools = URL(fileURLWithPath: shell).deletingLastPathComponent().appendingPathComponent("spot-bin").path
            environment["PATH"] = "\(tools):\(environment["PATH"] ?? "")"
        }
        let fence = fenced?.words(in: environment) ?? []
        let errors = errorOutput
        signal(SIGPIPE, SIG_IGN)
        guard !isStopped else {
            lock.withLock { ended = true }
            return abandon()
        }
        let started: pid_t
        do {
            started = try spawn(input: hasInput ? input.fileHandleForReading : nil, output: output.fileHandleForWriting, errors: errors.fileHandleForWriting, environment: environment, fence: fence)
        } catch {
            abandon()
            return finish(throwing: error)
        }
        if hasInput { try? input.fileHandleForReading.close() }
        try? output.fileHandleForWriting.close()
        try? errors.fileHandleForWriting.close()
        Lifeline.shared.enter(started)
        let (wasStopped, starts) = lock.withLock {
            id = started
            return (stopped, startHandlers)
        }
        starts.forEach { $0(started) }
        follow()
        watchExit(of: started)
        if wasStopped { stopGroup() }
        if let text { writeAndClose(text) }
        if let limit {
            lock.withLock { limitEnd = clock.now().addingTimeInterval(limit) }
            armLimit()
        }
    }

    private func armLimit() {
        let (turn, end) = lock.withLock { (limitTurn, limitEnd) }
        guard let end else { return }
        clock.after(end.timeIntervalSince(clock.now())) { [weak self] in
            guard let self, lock.withLock({ (limitsSilence || !hasFrame) && limitHolds == 0 && limitTurn == turn }) else { return }
            stop(because: SpotError.timedOut)
        }
    }

    func holdLimit() {
        lock.withLock {
            limitHolds += 1
            guard limitHolds == 1 else { return }
            heldSince = clock.now()
            limitTurn += 1
        }
    }

    func releaseLimit() {
        let isFree = lock.withLock {
            limitHolds = max(0, limitHolds - 1)
            guard limitHolds == 0, let since = heldSince else { return false }
            heldSince = nil
            limitTurn += 1
            limitEnd = limitEnd?.addingTimeInterval(clock.now().timeIntervalSince(since))
            return true
        }
        if isFree { armLimit() }
    }

    public func send(_ message: Message, id: Int) {
        send(text: message.block(id: id))
    }

    public func send(text: String) {
        let handle = input.fileHandleForWriting
        writes.async { try? handle.write(contentsOf: Data(text.utf8)) }
    }

    public func end() {
        closeInput()
        let jobs = lock.withLock {
            isInputClosed = true
            defer { jobHandlers = [] }
            return stopped || isGroupGone || id <= 0 ? [] : jobHandlers
        }
        jobs.forEach { $0() }
    }

    public func stop() {
        stop(because: nil)
    }

    public var errors: String {
        errorText.text
    }

    public var errorBytes: Data {
        errorText.bytes
    }

    public var failedFrame: String? {
        lock.withLock { unended }
    }

    public var isStopped: Bool {
        lock.withLock { stopped }
    }

    public var isRunning: Bool {
        lock.withLock { id > 0 && waitStatus == nil }
    }

    public var time: ProcessTime {
        let (id, endTime) = lock.withLock { (self.id, self.endTime) }
        if let endTime { return endTime }
        guard id > 0 else { return .zero }
        return ProcessTime(of: id) ?? .zero
    }

    func onStart(_ handler: @escaping @Sendable (pid_t) -> Void) {
        lock.withLock { startHandlers.append(handler) }
    }

    func onExit(_ handler: @escaping @Sendable (ProcessTime) -> Void) {
        lock.withLock { exitHandlers.append(handler) }
    }

    var isLive: Bool {
        !lock.withLock { ended }
    }

    var needsFinish: Bool {
        lock.withLock { !ended || lateKill != nil || !isGroupGone }
    }

    func onGroupEnd(_ handler: @escaping @Sendable () -> Void) {
        lock.withLock { groupEndHandlers.append(handler) }
    }

    var lateErrors: String {
        lateErrorText.text
    }

    func onLateFrame(_ handler: @escaping @Sendable (String) -> Void) {
        lock.withLock { lateHandlers.append(handler) }
    }

    func onJob(_ handler: @escaping @Sendable () -> Void) {
        lock.withLock { jobHandlers.append(handler) }
    }

    var holdsJob: Bool {
        lock.withLock { (waitStatus != nil || isInputClosed) && id > 0 && !isGroupGone && !stopped }
    }

    func endJob() {
        guard lock.withLock({ id > 0 && !isGroupGone }) else { return }
        stopGroup()
    }

    func leave() {
        if case .stays = mode {
            closeInput()
        } else {
            stop()
        }
    }

    func finish(by deadline: Date) {
        _ = waitForExit(seconds: deadline.timeIntervalSinceNow)
        while hasGroup, Date() < deadline { Thread.sleep(forTimeInterval: Self.forcePause) }
        guard hasGroup else { return }
        deliver(SIGTERM)
        Thread.sleep(forTimeInterval: Self.forcePause)
        deliver(SIGKILL)
    }

    private func closeInput() {
        let handle = input.fileHandleForWriting
        writes.async { try? handle.close() }
    }

    private func writeAndClose(_ text: String) {
        let handle = input.fileHandleForWriting
        DispatchQueue.global().async {
            try? handle.write(contentsOf: Data(text.utf8))
            try? handle.close()
        }
    }

    private func stop(because error: Error?) {
        let continuation: AsyncThrowingStream<String, Error>.Continuation? = lock.withLock {
            guard !stopped, !ended else { return nil }
            stopped = true
            return self.continuation
        }
        guard let continuation else { return }
        stopGroup()
        continuation.finish(throwing: error)
    }

    private func stopGroup() {
        let stop = lock.withLock {
            stops += 1
            lateKill = stops
            return stops
        }
        deliver(SIGTERM)
        stopClock.after(stopPause) { [self] in killLate(stop) }
    }

    private func killLate(_ stop: Int) {
        lock.withLock {
            guard lateKill == stop else { return }
            lateKill = nil
            if id > 0 { kill(-id, SIGKILL) }
        }
    }

    private var hasGroup: Bool {
        let id = lock.withLock { self.id }
        return id > 0 && kill(-id, 0) == 0
    }

    private func deliver(_ number: Int32) {
        let id = lock.withLock { self.id }
        if id > 0 { kill(-id, number) }
    }

    private func follow() {
        let sources = [output, errorOutput].map { pipe in
            let descriptor = pipe.fileHandleForReading.fileDescriptor
            _ = fcntl(descriptor, F_SETFL, fcntl(descriptor, F_GETFL) | O_NONBLOCK)
            return DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: reading)
        }
        reading.sync {
            outputSource = sources[0]
            errorSource = sources[1]
        }
        sources[0].setEventHandler { [self] in drain(isOutput: true) }
        sources[1].setEventHandler { [self] in drain(isOutput: false) }
        sources.forEach { $0.resume() }
    }

    private func drain(isOutput: Bool) {
        guard let source = isOutput ? outputSource : errorSource else { return }
        let descriptor = Int32(source.handle)
        while true {
            let count = buffer.withUnsafeMutableBytes { read(descriptor, $0.baseAddress, $0.count) }
            if count > 0 {
                autoreleasepool { take(Data(buffer[..<count]), isOutput: isOutput) }
                continue
            }
            if count < 0, errno == EINTR { continue }
            guard count == 0 else { return }
            source.cancel()
            if isOutput {
                outputSource = nil
                DispatchQueue.global().async { [self] in answerAfterOutput() }
            } else {
                errorSource = nil
                errorsClosed.signal()
            }
            return
        }
    }

    private func take(_ data: Data, isOutput: Bool) {
        guard isOutput else {
            lastErrors.take(data)
            if isAnswered { lateErrorText.take(data) }
            return errorText.take(data)
        }
        guard !isAnswered else { return late(lock.withLock { reader.read(data) }) }
        let (frames, isOverLimit) = lock.withLock { (reader.read(data), reader.isOverLimit) }
        for frame in frames { yield(frame) }
        if isOverLimit { stop(because: SpotError.tooLarge) }
    }

    private func answerAfterOutput() {
        _ = waitForExit(seconds: Self.exitPause)
        _ = errorsClosed.wait(timeout: .now() + Self.errorsPause)
        reading.async { [self] in answer() }
    }

    private func answerAtExit() {
        reading.async { [self] in
            drain(isOutput: true)
            drain(isOutput: false)
            answer()
        }
    }

    private func late(_ frames: [String]) {
        let handlers = lock.withLock { lateHandlers }
        for frame in frames { handlers.forEach { $0(frame) } }
    }

    private func answer() {
        guard !isAnswered else {
            guard outputSource == nil else { return }
            late(lock.withLock { reader.finish() }.map { [$0] } ?? [])
            return lock.withLock { lateHandlers = [] }
        }
        isAnswered = true
        let hasExited = lock.withLock { waitStatus != nil }
        let given = fix()
        guard !isStopped else { return lock.withLock { ended = true } }
        if hasExited, exitCode != 0 {
            let line = lastErrors.text
            let last = lock.withLock { reader.finish() }
            lock.withLock { unended = last }
            let root = last.map(FrameRoot.init(text:))
            finish(throwing: SpotError.failed(exitCode, line, fix: root?.link.flatMap(URL.init(string:)) ?? given).taking(root?.failure))
            return
        }
        if let frame = lock.withLock({ reader.finish() }) { yield(frame) }
        finish(throwing: nil)
    }

    private func yield(_ frame: String) {
        let (continuation, rearms): (AsyncThrowingStream<String, Error>.Continuation?, Bool) = lock.withLock {
            guard !stopped else { return (nil, false) }
            hasFrame = true
            guard limitsSilence, let limit, limitHolds == 0 else { return (self.continuation, false) }
            limitTurn += 1
            limitEnd = clock.now().addingTimeInterval(limit)
            return (self.continuation, true)
        }
        if rearms { armLimit() }
        continuation?.yield(frame)
    }

    private func finish(throwing error: Error?) {
        let continuation: AsyncThrowingStream<String, Error>.Continuation? = lock.withLock {
            ended = true
            hasFrame = true
            return self.continuation
        }
        continuation?.finish(throwing: error)
    }

    private var exitCode: Int32 {
        let status = lock.withLock { self.waitStatus } ?? 0
        return status & 0x7f == 0 ? (status >> 8) & 0xff : status & 0x7f
    }

    private func abandon() {
        for handle in [input.fileHandleForReading, output.fileHandleForReading, output.fileHandleForWriting, errorOutput.fileHandleForReading, errorOutput.fileHandleForWriting] {
            try? handle.close()
        }
        closeInput()
        let (handlers, ends) = lock.withLock {
            endTime = .zero
            isGroupGone = true
            defer {
                exitHandlers = []
                groupEndHandlers = []
            }
            return (exitHandlers, groupEndHandlers)
        }
        handlers.forEach { $0(.zero) }
        ends.forEach { $0() }
    }

    private static func named(_ path: String, as name: String?) -> [String] {
        guard let name, name != path else { return [path] }
        return ["/bin/bash", "-c", "exec -a \"$0\" \"$@\"", name, path]
    }

    private func spawn(input: FileHandle?, output: FileHandle, errors: FileHandle, environment: [String: String], fence wrapper: [String]) throws -> pid_t {
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        if let input {
            posix_spawn_file_actions_adddup2(&actions, input.fileDescriptor, STDIN_FILENO)
        } else {
            posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
        }
        posix_spawn_file_actions_adddup2(&actions, output.fileDescriptor, STDOUT_FILENO)
        posix_spawn_file_actions_adddup2(&actions, errors.fileDescriptor, STDERR_FILENO)
        if let folder { posix_spawn_file_actions_addchdir(&actions, folder.path) }
        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_CLOEXEC_DEFAULT))
        posix_spawnattr_setpgroup(&attributes, 0)
        var all = sigset_t()
        sigfillset(&all)
        posix_spawnattr_setsigdefault(&attributes, &all)
        var none = sigset_t()
        sigemptyset(&none)
        posix_spawnattr_setsigmask(&attributes, &none)
        let words = (wrapper.isEmpty ? [name ?? url.path] + arguments : wrapper + Self.named(url.path, as: name) + arguments).map { strdup($0) } + [nil]
        let pairs = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer { (words + pairs).forEach { free($0) } }
        var started: pid_t = 0
        let code = posix_spawn(&started, wrapper.first ?? url.path, &actions, &attributes, words, pairs)
        guard code == 0 else {
            guard code == ENOENT || code == EACCES else { throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO) }
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: url.path, NSURLErrorKey: url])
        }
        return started
    }

    static func detached(_ words: [String], input: Int32) -> pid_t? {
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, input, STDIN_FILENO)
        posix_spawn_file_actions_addopen(&actions, STDOUT_FILENO, "/dev/null", O_WRONLY, 0)
        posix_spawn_file_actions_addopen(&actions, STDERR_FILENO, "/dev/null", O_WRONLY, 0)
        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT))
        posix_spawnattr_setpgroup(&attributes, 0)
        let arguments = words.map { strdup($0) } + [nil]
        let pairs = [strdup("PATH=/usr/bin:/bin"), nil]
        defer { (arguments + pairs).forEach { free($0) } }
        var started: pid_t = 0
        guard let path = words.first, posix_spawn(&started, path, &actions, &attributes, arguments, pairs) == 0 else { return nil }
        return started
    }

    private func watchExit(of started: pid_t) {
        let watch = DispatchSource.makeProcessSource(identifier: started, eventMask: .exit, queue: .global(qos: .userInteractive))
        watch.setEventHandler { [self] in reap(started) }
        lock.withLock { exitWatch = watch }
        watch.resume()
        var info = siginfo_t()
        if waitid(P_PID, id_t(started), &info, WEXITED | WNOHANG | WNOWAIT) == 0, info.si_pid == started { reap(started) }
    }

    private func reap(_ started: pid_t) {
        let isFirst = lock.withLock {
            guard let watch = exitWatch else { return false }
            watch.cancel()
            exitWatch = nil
            return true
        }
        guard isFirst else { return }
        let read = ProcessTime(of: started)
        lock.withLock { endTime = read }
        var code: Int32 = 0
        var usage = rusage()
        var result: pid_t = -1
        repeat { result = wait4(started, &code, 0, &usage) } while result == -1 && errno == EINTR
        if let pass = lock.withLock({ sitePass }) { SiteProxy.shared.end(pass) }
        if result == -1 { code = 1 << 8 }
        let time = read ?? ProcessTime(usage)
        let handlers = lock.withLock {
            waitStatus = code
            endTime = time
            defer { exitHandlers = [] }
            return exitHandlers
        }
        handlers.forEach { $0(time) }
        exit.signal()
        answerAtExit()
        guard kill(-started, 0) == 0 else { return endGroup(started) }
        let watch = GroupWatch(group: started) { [weak self] in self?.endGroup(started) }
        let jobs = lock.withLock {
            groupWatch = watch
            defer { jobHandlers = [] }
            return stopped ? [] : jobHandlers
        }
        jobs.forEach { $0() }
        watch.start()
    }

    private func endGroup(_ started: pid_t) {
        let ends = lock.withLock {
            Lifeline.shared.leave(started)
            lateKill = nil
            id = 0
            isGroupGone = true
            groupWatch = nil
            jobHandlers = []
            defer { groupEndHandlers = [] }
            return groupEndHandlers
        }
        reading.async { [self] in
            drain(isOutput: true)
            drain(isOutput: false)
            ends.forEach { $0() }
        }
    }

    private func waitForExit(seconds: TimeInterval) -> Bool {
        guard exit.wait(timeout: .now() + max(seconds, 0)) == .success else { return false }
        exit.signal()
        return true
    }
}

private final class LastLine: @unchecked Sendable {
    private static let limit = 16 * 1024
    private static let breaks: Set<UInt8> = [UInt8(ascii: "\n"), UInt8(ascii: "\r")]

    private let lock = NSLock()
    private var bytes = Data()

    func take(_ data: Data) {
        lock.withLock {
            bytes.append(data)
            guard let end = bytes.lastIndex(where: { !Self.breaks.contains($0) }) else { return bytes.removeAll() }
            let start = bytes[..<end].lastIndex(of: UInt8(ascii: "\n")).map { $0 + 1 } ?? bytes.startIndex
            var cut = max(start, end + 1 - Self.limit)
            while cut < end, bytes[cut] & 0xC0 == 0x80 { cut += 1 }
            bytes = Data(bytes[cut..<min(end + 2, bytes.endIndex)])
        }
    }

    var text: String {
        lock.withLock { String(decoding: bytes, as: UTF8.self).split(whereSeparator: \.isNewline).last.map(String.init) ?? "" }
    }
}

private final class ErrorTail: @unchecked Sendable {
    private let limit: Int?
    private let lock = NSLock()
    private var held = Data()

    init(limit: Int?) {
        self.limit = limit
    }

    func take(_ data: Data) {
        lock.withLock {
            held.append(data)
            guard let limit, held.count > 2 * limit else { return }
            var cut = held.endIndex - limit
            while cut < held.endIndex, held[cut] & 0xC0 == 0x80 { cut += 1 }
            held = Data(held[cut...])
        }
    }

    var text: String {
        String(decoding: self.bytes, as: UTF8.self)
    }

    var bytes: Data {
        lock.withLock { held }
    }
}
