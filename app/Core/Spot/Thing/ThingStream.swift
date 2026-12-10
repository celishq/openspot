import Foundation

final class ThingStream: @unchecked Sendable {
    enum Source {
        case bytes(Data)
        case file(String)
    }

    static let chunk = 1 << 20
    private let lock = NSLock()
    private var source: Source?
    private var handle: FileHandle?

    init(_ source: Source) {
        self.source = source
    }

    convenience init(_ value: Thing) {
        switch value.payload {
        case .files(let files): self.init(files.paths.first.map(Source.file) ?? .bytes(Data()))
        case .url(let text), .text(let text): self.init(.bytes(Data(text.utf8)))
        }
    }

    var pipe: @Sendable () async -> Data? {
        { [self] in next() }
    }

    func next() -> Data? {
        lock.withLock {
            switch source {
            case nil:
                return nil
            case .bytes(let data):
                source = nil
                return data.isEmpty ? nil : data
            case .file(let path):
                if handle == nil { handle = FileHandle(forReadingAtPath: path) }
                if let piece = try? handle?.read(upToCount: Self.chunk), !piece.isEmpty { return piece }
                try? handle?.close()
                handle = nil
                source = nil
                return nil
            }
        }
    }
}
