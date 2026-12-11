import Foundation

struct PictureSequence {
    enum Fault: Error, Equatable {
        case tooLarge
        case unknown
    }

    private enum Part {
        case start
        case png
        case jpegMarks
        case jpegScan
    }

    private static let png: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
    private static let jpeg: [UInt8] = [0xFF, 0xD8, 0xFF]
    private static let pngEnd: [UInt8] = Array("IEND".utf8)

    let limit: Int
    private var bytes: [UInt8] = []
    private var scan = 0
    private var part = Part.start

    init(limit: Int) {
        self.limit = limit
    }

    mutating func take(_ chunk: Data) throws(Fault) -> Data? {
        bytes.append(contentsOf: chunk)
        var last: Data?
        while let end = try end() {
            last = Data(bytes[..<end])
            bytes.removeFirst(end)
            scan = 0
            part = .start
        }
        guard bytes.count <= limit else { throw .tooLarge }
        return last
    }

    private mutating func end() throws(Fault) -> Int? {
        while true {
            switch part {
            case .start:
                guard !bytes.isEmpty else { return nil }
                switch PictureFormat(bytes: Data(bytes.prefix(Self.png.count))) {
                case .jpeg:
                    part = .jpegMarks
                    scan = 2
                case .png:
                    part = .png
                    scan = Self.png.count
                case _ where bytes.count < Self.png.count && (Self.png.starts(with: bytes) || Self.jpeg.starts(with: bytes)):
                    return nil
                default:
                    throw .unknown
                }
            case .png:
                guard scan + 8 <= bytes.count else { return nil }
                let length = bytes[scan..<scan + 4].reduce(0) { $0 << 8 | Int($1) }
                let next = scan + 12 + length
                guard next <= limit else { throw .tooLarge }
                guard next <= bytes.count else { return nil }
                if Array(bytes[scan + 4..<scan + 8]) == Self.pngEnd { return next }
                scan = next
            case .jpegMarks:
                guard scan + 1 < bytes.count else { return nil }
                guard bytes[scan] == 0xFF else { throw .unknown }
                let mark = bytes[scan + 1]
                if mark == 0xFF {
                    scan += 1
                } else if mark == 0xD9 {
                    return scan + 2
                } else if mark == 0x01 || (0xD0...0xD7).contains(mark) {
                    scan += 2
                } else {
                    guard scan + 3 < bytes.count else { return nil }
                    scan += 2 + (Int(bytes[scan + 2]) << 8 | Int(bytes[scan + 3]))
                    if mark == 0xDA { part = .jpegScan }
                }
            case .jpegScan:
                while scan + 1 < bytes.count, bytes[scan] != 0xFF || bytes[scan + 1] == 0x00 || (0xD0...0xD7).contains(bytes[scan + 1]) {
                    scan += 1
                }
                guard scan + 1 < bytes.count else { return nil }
                part = .jpegMarks
            }
        }
    }
}
