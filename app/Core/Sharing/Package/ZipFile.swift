import Compression
import Foundation

struct ZipFile {
    struct Entry: Equatable {
        let path: String
        let mode: Int
        let size: Int
        fileprivate let method: UInt16
        fileprivate let checksum: UInt32
        fileprivate let packed: Int
        fileprivate let offset: Int

        var isFolder: Bool {
            path.hasSuffix("/")
        }

        var isLink: Bool {
            mode & Int(S_IFMT) == Int(S_IFLNK)
        }

        var isExecutable: Bool {
            mode & 0o111 != 0
        }
    }

    static let start = Data([0x50, 0x4B, 0x03, 0x04])
    static let end = Data([0x50, 0x4B, 0x05, 0x06])
    static let listed = Data([0x50, 0x4B, 0x01, 0x02])
    private static let endLength = 22
    private static let listedLength = 46
    private static let startLength = 30
    private static let commentLimit = 65_535
    private static let pathLimit = 1024
    private static let wide = Data([0x50, 0x4B, 0x06, 0x06])
    private static let wideLink = Data([0x50, 0x4B, 0x06, 0x07])
    private static let wideLength = 56
    private static let wideLinkLength = 20
    private static let wideKind = 1
    private static let isWide = Int(UInt32.max)
    private static let oldNames = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.dosLatinUS.rawValue)))
    private static let chunk = 65_536
    static let unixMark: UInt16 = 3
    private static let unix: Set<UInt8> = [UInt8(unixMark), 19]
    private static let macNames = "__MACOSX"
    private static let macMark = "._"
    private static let checksums: [UInt32] = (0..<256).map { byte in
        (0..<8).reduce(UInt32(byte)) { rest, _ in rest & 1 == 1 ? 0xEDB8_8320 ^ (rest >> 1) : rest >> 1 }
    }

    private static let unread = SpotError.fault("Openspot cannot read this file. It may be damaged.")

    let entries: [Entry]
    private let data: Data

    init?(contentsOf url: URL) throws {
        let size = try? FileManager.default.attributesOfItem(atPath: url.resolvingSymlinksInPath().path)[.size] as? Int
        guard size ?? 0 <= 2 * SpotPackage.sizeLimit else { throw SpotPackage.tooLarge(SpotPackage.sizeLimit) }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        try self.init(data)
    }

    init?(_ data: Data) throws {
        guard data.starts(with: Self.start) else { return nil }
        self.data = data
        entries = try Self.entries(of: data)
    }

    var size: Int {
        entries.reduce(0) { $0 + $1.size }
    }

    func contents(of entry: Entry) throws -> Data {
        let head = try Self.part(of: data, at: entry.offset, count: Self.startLength)
        guard head.starts(with: Self.start) else { throw Self.unread }
        let skipped = Self.startLength + Self.short(head, 26) + Self.short(head, 28)
        let packed = try Self.part(of: data, at: entry.offset + skipped, count: entry.packed)
        let contents = switch entry.method {
        case 0: packed
        case 8: try Self.inflated(packed, limit: entry.size)
        default: throw Self.unread
        }
        guard contents.count == entry.size, Self.checksum(of: contents) == entry.checksum else { throw Self.unread }
        return contents
    }

    private static func entries(of data: Data) throws -> [Entry] {
        let tail = max(0, data.count - endLength - commentLimit)
        guard let found = data.range(of: end, options: .backwards, in: tail..<data.count) else { throw unread }
        let foot = try part(of: data, at: found.lowerBound, count: endLength)
        var (count, place) = (short(foot, 10), long(foot, 16))
        if let link = try? part(of: data, at: found.lowerBound - wideLinkLength, count: wideLinkLength), link.starts(with: wideLink) {
            let foot = try part(of: data, at: try whole(link, 8), count: wideLength)
            guard foot.starts(with: wide) else { throw unread }
            (count, place) = (try whole(foot, 32), try whole(foot, 48))
        }
        guard count <= data.count / listedLength else { throw unread }
        var entries: [Entry] = []
        for _ in 0..<count {
            let head = try part(of: data, at: place, count: listedLength)
            guard head.starts(with: listed), short(head, 8) & 1 == 0 else { throw unread }
            let length = short(head, 28)
            let name = try part(of: data, at: place + listedLength, count: length)
            guard length <= pathLimit, let path = String(data: name, encoding: .utf8) ?? String(data: name, encoding: oldNames) else { throw unread }
            let extra = try part(of: data, at: place + listedLength + length, count: short(head, 30))
            let (size, packed, offset) = try facts(head, extra)
            place += listedLength + length + extra.count + short(head, 32)
            let names = path.split(separator: "/")
            guard names.first != macNames[...], names.last?.hasPrefix(macMark) != true else { continue }
            entries.append(Entry(
                path: path, mode: unix.contains(head[5]) ? long(head, 38) >> 16 : 0, size: size,
                method: UInt16(short(head, 10)), checksum: UInt32(long(head, 16)), packed: packed, offset: offset
            ))
        }
        guard entries.allSatisfy({ $0.packed <= data.count }), entries.reduce(0, { $0 + $1.packed }) <= data.count else { throw unread }
        return entries
    }

    private static func facts(_ head: Data, _ extra: Data) throws -> (size: Int, packed: Int, offset: Int) {
        var values = [long(head, 24), long(head, 20), long(head, 42)]
        var place = 0
        while values.contains(isWide), place + 4 <= extra.count {
            let (kind, length) = (short(extra, place), short(extra, place + 2))
            if kind == wideKind {
                var field = place + 4
                for index in values.indices where values[index] == isWide {
                    values[index] = try whole(try part(of: extra, at: field, count: 8), 0)
                    field += 8
                }
                break
            }
            place += 4 + length
        }
        return (values[0], values[1], values[2])
    }

    private static func part(of data: Data, at offset: Int, count: Int) throws -> Data {
        guard offset >= 0, count >= 0, offset <= data.count - count else { throw unread }
        return Data(data[offset..<offset + count])
    }

    private static func short(_ data: Data, _ offset: Int) -> Int {
        Int(data[offset]) | Int(data[offset + 1]) << 8
    }

    private static func long(_ data: Data, _ offset: Int) -> Int {
        short(data, offset) | short(data, offset + 2) << 16
    }

    private static func whole(_ data: Data, _ offset: Int) throws -> Int {
        guard long(data, offset + 4) == 0 else { throw unread }
        return long(data, offset)
    }

    private static func inflated(_ packed: Data, limit: Int) throws -> Data {
        var place = 0
        var contents = Data()
        do {
            let filter = try InputFilter<Data>(.decompress, using: .zlib) { count in
                let next = packed[place..<min(place + count, packed.count)]
                place += next.count
                return next.isEmpty ? nil : next
            }
            while contents.count <= limit, let next = try filter.readData(ofLength: chunk), !next.isEmpty { contents += next }
        } catch {
            throw unread
        }
        return contents
    }

    static func checksum(of data: Data) -> UInt32 {
        ~data.reduce(~0) { rest, byte in checksums[Int(UInt8(truncatingIfNeeded: rest) ^ byte)] ^ (rest >> 8) }
    }
}
