import Foundation

public struct SpotLines: Equatable, Sendable {
    public enum Role: Equatable, Sendable {
        case field, blank, end, fault
    }

    public struct Fault: Equatable, Sendable {
        public let line: Int
        public let words: String

        public var text: String {
            "line \(line) \(words)"
        }
    }

    public static let frameEnd = "---"

    private static let newLine = UInt8(ascii: "\n")
    private static let carriageReturn = UInt8(ascii: "\r")
    private static let equalsSign = UInt8(ascii: "=")
    private static let backslash = UInt8(ascii: "\\")
    private static let letterN = UInt8(ascii: "n")
    private static let letterR = UInt8(ascii: "r")
    private static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]
    private static let callKey = RootKey.call.rawValue
    private static let endKey = RootKey.end.rawValue

    public private(set) var blocks: [TextBlock] = []
    public private(set) var call: String?
    public private(set) var end: String?
    public private(set) var faults: [Fault] = []

    public init(_ text: String, isFrame: Bool = true) {
        var fields: [TextBlock.Field] = []
        var firstLine: String?
        var firstNumber = 0
        var kinds: [String: String] = [:]
        var startsFrame = true
        func close() {
            defer {
                fields = []
                firstLine = nil
            }
            guard let line = firstLine, let head = fields.first else { return }
            if startsFrame, RootKey.answers.contains(head.key) { kinds = [:] }
            startsFrame = false
            if isFrame, !head.value.isEmpty, !RootKey.answers.contains(head.key) {
                if let kind = kinds[head.value], kind != head.key {
                    faults.append(Fault(line: firstNumber, words: "gives \(head.value), a \(kind), the kind \(head.key), so Openspot skips the block"))
                    return
                }
                kinds[head.value] = head.key
            }
            blocks.append(TextBlock(fields: fields, firstLine: line))
        }
        var text = text
        text.withUTF8 { bytes in
            var start = Self.startsWithMark(bytes) ? Self.byteOrderMark.count : 0
            var number = 0
            while start <= bytes.count {
                let lineEnd = Self.next(Self.newLine, in: bytes, from: start, to: bytes.count)
                guard start < bytes.count || lineEnd > start else { break }
                number += 1
                defer { start = lineEnd + 1 }
                let stop = lineEnd > start && bytes[lineEnd - 1] == Self.carriageReturn ? lineEnd - 1 : lineEnd
                switch Self.role(bytes, start, stop) {
                case .blank:
                    close()
                    continue
                case .end:
                    close()
                    startsFrame = true
                    call = nil
                    end = nil
                    continue
                case .fault:
                    faults.append(Fault(line: number, words: "has no =, so Openspot skips it. Print each value from data with openspot_kv or esc"))
                    continue
                case .field:
                    break
                }
                let equals = Self.next(Self.equalsSign, in: bytes, from: start, to: stop)
                guard equals > start else { continue }
                let key = Self.string(bytes, start, equals)
                guard let value = Self.unescaped(bytes, equals + 1, stop) else {
                    faults.append(Fault(line: number, words: "has a backslash that starts no escape, so Openspot skips it. Write a backslash as \\\\"))
                    continue
                }
                if isFrame, key == Self.callKey || key == Self.endKey {
                    let named = key == Self.endKey && value.isEmpty ? "0" : value
                    guard Self.isNumber(named) else {
                        faults.append(Fault(line: number, words: "has \(key)=\(value), which names no call, so Openspot skips it. Write a number with no leading 0"))
                        continue
                    }
                    if let other = call ?? end, other != named {
                        faults.append(Fault(line: number, words: "names call \(named) in a frame of call \(other), so Openspot skips it. Print each call's frame apart"))
                        continue
                    }
                    if key == Self.callKey { call = named } else { end = named }
                    continue
                }
                if firstLine == nil {
                    firstLine = Self.string(bytes, start, stop)
                    firstNumber = number
                }
                fields.append(TextBlock.Field(key: key, value: value))
            }
        }
        close()
    }

    public static func role(of line: String) -> Role {
        var line = line
        return line.withUTF8 { bytes in
            let stop = bytes.last == carriageReturn ? bytes.count - 1 : bytes.count
            return role(bytes, 0, stop)
        }
    }

    public static func droppingMark(_ data: Data) -> Data {
        data.starts(with: byteOrderMark) ? data.dropFirst(byteOrderMark.count) : data
    }

    public static func escaped(_ value: String) -> String {
        var value = value
        return value.withUTF8 { bytes in
            String(unsafeUninitializedCapacity: bytes.count * 2) { out in
                var written = 0
                for byte in bytes {
                    let escape: UInt8? = switch byte {
                    case backslash: backslash
                    case newLine: letterN
                    case carriageReturn: letterR
                    default: nil
                    }
                    if let escape {
                        out[written] = backslash
                        out[written + 1] = escape
                        written += 2
                    } else {
                        out[written] = byte
                        written += 1
                    }
                }
                return written
            }
        }
    }

    private static func role(_ bytes: UnsafeBufferPointer<UInt8>, _ start: Int, _ stop: Int) -> Role {
        if stop == start { return .blank }
        if stop - start == 3, bytes[start] == UInt8(ascii: "-"), bytes[start + 1] == UInt8(ascii: "-"), bytes[start + 2] == UInt8(ascii: "-") { return .end }
        return next(equalsSign, in: bytes, from: start, to: stop) == stop ? .fault : .field
    }

    private static func startsWithMark(_ bytes: UnsafeBufferPointer<UInt8>) -> Bool {
        bytes.count >= byteOrderMark.count && bytes[0] == byteOrderMark[0] && bytes[1] == byteOrderMark[1] && bytes[2] == byteOrderMark[2]
    }

    private static func isNumber(_ text: String) -> Bool {
        guard let first = text.utf8.first, text.utf8.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }) else { return false }
        return first != UInt8(ascii: "0") || text.utf8.count == 1
    }

    private static func unescaped(_ bytes: UnsafeBufferPointer<UInt8>, _ start: Int, _ end: Int) -> String? {
        var isValid = true
        let value = String(unsafeUninitializedCapacity: end - start) { out in
            var read = start
            var written = 0
            while read < end {
                let slash = next(backslash, in: bytes, from: read, to: end)
                written += copy(bytes, read, slash, to: out, at: written)
                guard slash < end else { break }
                guard slash + 1 < end else {
                    isValid = false
                    break
                }
                switch bytes[slash + 1] {
                case letterN: out[written] = newLine
                case letterR: out[written] = carriageReturn
                case backslash: out[written] = backslash
                default:
                    isValid = false
                    return written
                }
                written += 1
                read = slash + 2
            }
            return written
        }
        return isValid ? value : nil
    }

    private static func string(_ bytes: UnsafeBufferPointer<UInt8>, _ start: Int, _ end: Int) -> String {
        String(decoding: UnsafeBufferPointer(rebasing: bytes[start..<end]), as: UTF8.self)
    }

    private static func next(_ byte: UInt8, in bytes: UnsafeBufferPointer<UInt8>, from start: Int, to end: Int) -> Int {
        guard start < end, let base = bytes.baseAddress, let found = memchr(base + start, Int32(byte), end - start) else { return end }
        return UnsafePointer(found.assumingMemoryBound(to: UInt8.self)) - base
    }

    private static func copy(_ bytes: UnsafeBufferPointer<UInt8>, _ start: Int, _ end: Int, to out: UnsafeMutableBufferPointer<UInt8>, at offset: Int) -> Int {
        guard start < end, let source = bytes.baseAddress, let target = out.baseAddress else { return 0 }
        memcpy(target + offset, source + start, end - start)
        return end - start
    }
}
