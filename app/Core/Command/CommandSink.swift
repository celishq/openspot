import Foundation

public protocol CommandSink: Sendable {
    func write(_ bytes: Data, isError: Bool)
    func drained() async -> Bool
    func handOff() -> FileHandle?
}

extension CommandSink {
    public func drained() async -> Bool {
        true
    }

    public func handOff() -> FileHandle? {
        nil
    }
}
