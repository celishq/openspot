import Foundation

public protocol ByteStream: Sendable {
    func next() async -> Data?
    func bytes() async -> Data
}

extension ByteStream {
    public func bytes() async -> Data {
        var all = Data()
        while let chunk = await next() { all.append(chunk) }
        return all
    }

    func text() async -> String {
        String(decoding: await bytes(), as: UTF8.self)
    }

    func pump(into output: CommandOutput) async -> Bool {
        while let chunk = await next() {
            output.write(chunk)
            guard await output.drained() else { return false }
        }
        return true
    }
}
