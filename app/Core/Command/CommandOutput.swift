import Foundation

public final class CommandOutput: @unchecked Sendable {
    static let brokenPipeCode: Int32 = 141
    public static let readerLimit: TimeInterval = 300

    public let isTerminal: Bool
    private let sink: (any CommandSink)?
    private let lock = NSLock()
    private var output = Data()
    private var errors = Data()

    public init(isTerminal: Bool = false, sink: (any CommandSink)? = nil) {
        self.isTerminal = isTerminal
        self.sink = sink
    }

    public func handOff() -> FileHandle? {
        sink?.handOff()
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

    func refuseBinary(_ what: String) throws {
        guard isTerminal else { return }
        throw SpotError.fault("Openspot cannot write \(what) to the terminal. Name a file, or pipe it to a command.")
    }

    func drained() async -> Bool {
        await sink?.drained() ?? true
    }

    func bytes(ending answer: CommandAnswer) -> (output: Data, errors: String) {
        lock.withLock { (output + Data(answer.output.utf8), String(decoding: errors, as: UTF8.self) + answer.errors) }
    }

    private func take(_ bytes: Data, isError: Bool) {
        guard !bytes.isEmpty else { return }
        guard let sink else {
            return lock.withLock {
                if isError { errors.append(bytes) } else { output.append(bytes) }
            }
        }
        sink.write(bytes, isError: isError)
    }
}
