import CryptoKit
import Foundation

struct KeyStream {
    private let key: Data
    private let nonce: Data

    init(key: Data, nonce: Data) {
        self.key = key
        self.nonce = nonce
    }

    func applied(to data: Data) throws -> Data {
        let head = Data(zip(data.prefix(64), firstBlock).map { $0 ^ $1 })
        guard data.count > 64 else { return head }
        return try head + ChaChaPoly.seal(data.dropFirst(64), using: SymmetricKey(data: key), nonce: ChaChaPoly.Nonce(data: nonce)).ciphertext
    }

    private var firstBlock: [UInt8] {
        let start: [UInt32] = [0x6170_7865, 0x3320_646e, 0x7962_2d32, 0x6b20_6574] + Self.numbers(of: key) + [0] + Self.numbers(of: nonce)
        var block = start
        for _ in 0..<10 {
            for column in 0..<4 { Self.mix(&block, column, 4 + column, 8 + column, 12 + column) }
            for column in 0..<4 { Self.mix(&block, column, 4 + (column + 1) % 4, 8 + (column + 2) % 4, 12 + (column + 3) % 4) }
        }
        return zip(block, start).flatMap { number, first in withUnsafeBytes(of: (number &+ first).littleEndian) { Array($0) } }
    }

    private static func numbers(of data: Data) -> [UInt32] {
        let bytes = Array(data)
        return stride(from: 0, to: bytes.count, by: 4).map { place in
            (0..<4).reduce(UInt32(0)) { $0 | UInt32(bytes[place + $1]) << (8 * UInt32($1)) }
        }
    }

    private static func mix(_ block: inout [UInt32], _ a: Int, _ b: Int, _ c: Int, _ d: Int) {
        add(&block, a, b, into: d, turn: 16)
        add(&block, c, d, into: b, turn: 12)
        add(&block, a, b, into: d, turn: 8)
        add(&block, c, d, into: b, turn: 7)
    }

    private static func add(_ block: inout [UInt32], _ sum: Int, _ part: Int, into mixed: Int, turn: UInt32) {
        block[sum] = block[sum] &+ block[part]
        let value = block[mixed] ^ block[sum]
        block[mixed] = value << turn | value >> (32 - turn)
    }
}
