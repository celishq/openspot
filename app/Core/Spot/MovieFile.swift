import CoreGraphics
import Foundation

public struct MovieFile: Sendable {
    private static let boxLimit = 32 << 20
    private static let containers: Set<String> = ["moov", "trak"]

    public let path: String

    public init(path: String) {
        self.path = path
    }

    public func readSize() -> CGSize? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        var offset: UInt64 = 0
        while let head = Self.head(handle, at: offset) {
            if head.type == "moov" {
                guard head.size - head.start <= UInt64(Self.boxLimit), let body = try? handle.read(upToCount: Int(head.size - head.start)) else { return nil }
                return Self.size(in: body)
            }
            guard head.size >= head.start, head.size != .max else { return nil }
            offset += head.size
        }
        return nil
    }

    private static func head(_ handle: FileHandle, at offset: UInt64) -> (type: String, size: UInt64, start: UInt64)? {
        guard (try? handle.seek(toOffset: offset)) != nil, let bytes = try? handle.read(upToCount: 16), bytes.count >= 8 else { return nil }
        let type = String(decoding: bytes[4..<8], as: UTF8.self)
        let short = UInt64(word(bytes, at: 0))
        if short == 1, bytes.count == 16 {
            try? handle.seek(toOffset: offset + 16)
            return (type, UInt64(word(bytes, at: 8)) << 32 | UInt64(word(bytes, at: 12)), 16)
        }
        try? handle.seek(toOffset: offset + 8)
        return short == 0 ? (type, UInt64.max, 8) : (type, short, 8)
    }

    private static func size(in data: Data) -> CGSize? {
        var index = data.startIndex
        while index + 8 <= data.endIndex {
            let size = Int(word(data, at: index - data.startIndex))
            let type = String(decoding: data[index + 4..<index + 8], as: UTF8.self)
            guard size >= 8, index + size <= data.endIndex else { return nil }
            let body = data[index + 8..<index + size]
            if containers.contains(type), let found = Self.size(in: Data(body)) { return found }
            if type == "tkhd", let found = track(Data(body)) { return found }
            index += size
        }
        return nil
    }

    private static func track(_ body: Data) -> CGSize? {
        let matrix = body.first == 1 ? 52 : 40
        guard body.count >= matrix + 44 else { return nil }
        let width = CGFloat(word(body, at: matrix + 36)) / 65536
        let height = CGFloat(word(body, at: matrix + 40)) / 65536
        guard width > 0, height > 0 else { return nil }
        let turned = word(body, at: matrix) == 0 && word(body, at: matrix + 16) == 0
        return turned ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }

    private static func word(_ data: Data, at offset: Int) -> UInt32 {
        let start = data.startIndex + offset
        return data[start..<start + 4].reduce(0) { $0 << 8 | UInt32($1) }
    }
}
