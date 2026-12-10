import Foundation

public final class CommandOutput: @unchecked Sendable {
    public let isTerminal: Bool
    private let place: (@Sendable (_ bytes: Data, _ isError: Bool) -> Void)?
    private let copy: @Sendable () -> FileHandle?
    private let drain: (@Sendable () async -> Bool)?
    private let lock = NSLock()
    private var output = Data()
    private var errors = Data()

    public init(isTerminal: Bool = false, copy: @escaping @Sendable () -> FileHandle? = { nil }, place: @escaping @Sendable (_ bytes: Data, _ isError: Bool) -> Void, drain: (@Sendable () async -> Bool)? = nil) {
        self.isTerminal = isTerminal
        self.copy = copy
        self.place = place
        self.drain = drain
    }

    init() {
        isTerminal = false
        copy = { nil }
        place = nil
        drain = nil
    }

    public func stdoutCopy() -> FileHandle? {
        copy()
    }

    public func print(_ text: String) {
        take(Data(text.utf8), isError: false)
    }

    public func report(_ text: String) {
        take(Data(text.utf8), isError: true)
    }

    public func write(_ bytes: Data) {
        take(bytes, isError: false)
    }

    func drained() async -> Bool {
        await drain?() ?? true
    }

    func answer(ending answer: CommandAnswer) -> CommandAnswer {
        lock.withLock {
            CommandAnswer(output: String(decoding: output, as: UTF8.self) + answer.output, errors: String(decoding: errors, as: UTF8.self) + answer.errors, code: answer.code)
        }
    }

    func bytes(ending answer: CommandAnswer) -> (output: Data, errors: String) {
        lock.withLock { (output + Data(answer.output.utf8), String(decoding: errors, as: UTF8.self) + answer.errors) }
    }

    private func take(_ bytes: Data, isError: Bool) {
        guard !bytes.isEmpty else { return }
        guard let place else {
            return lock.withLock {
                if isError { errors.append(bytes) } else { output.append(bytes) }
            }
        }
        place(bytes, isError)
    }
}
