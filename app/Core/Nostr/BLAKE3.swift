import Foundation

public enum BLAKE3 {
    private static let iv: [UInt32] = [0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A, 0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19]
    private static let permutation = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]
    private static let chunkStart: UInt32 = 1
    private static let chunkEnd: UInt32 = 2
    private static let parent: UInt32 = 4
    private static let root: UInt32 = 8
    private static let blockLength = 64
    private static let chunkLength = 1024
    public static let prefix = "b3:"

    private struct Node {
        var chainingValue: [UInt32]
        var block: [UInt32]
        var counter: UInt64
        var length: UInt32
        var flags: UInt32

        var output: [UInt32] {
            Array(BLAKE3.compress(chainingValue, block, counter, length, flags)[0..<8])
        }

        var rootBytes: Data {
            let words = BLAKE3.compress(chainingValue, block, 0, length, flags | BLAKE3.root)
            var data = Data(capacity: 32)
            for word in words[0..<8] { withUnsafeBytes(of: word.littleEndian) { data.append(contentsOf: $0) } }
            return data
        }
    }

    public static func hash(_ data: Data) -> Data {
        let bytes = [UInt8](data)
        var stack: [[UInt32]] = []
        var chunk = 0
        while (chunk + 1) * chunkLength < bytes.count {
            var value = node(of: bytes[chunk * chunkLength..<(chunk + 1) * chunkLength], counter: UInt64(chunk)).output
            var total = chunk + 1
            while total & 1 == 0 {
                value = parentNode(stack.removeLast(), value).output
                total >>= 1
            }
            stack.append(value)
            chunk += 1
        }
        var last = node(of: bytes[(chunk * chunkLength)...], counter: UInt64(chunk))
        while let left = stack.popLast() {
            last = parentNode(left, last.output)
        }
        return last.rootBytes
    }

    public static func name(of data: Data) -> String {
        prefix + hash(data).hex
    }

    private static func node(of bytes: ArraySlice<UInt8>, counter: UInt64) -> Node {
        var value = iv
        var start = bytes.startIndex
        var flags = chunkStart
        while bytes.endIndex - start > blockLength {
            value = Array(compress(value, words(bytes[start..<start + blockLength]), counter, UInt32(blockLength), flags)[0..<8])
            start += blockLength
            flags = 0
        }
        return Node(chainingValue: value, block: words(bytes[start...]), counter: counter, length: UInt32(bytes.endIndex - start), flags: flags | chunkEnd)
    }

    private static func parentNode(_ left: [UInt32], _ right: [UInt32]) -> Node {
        Node(chainingValue: iv, block: left + right, counter: 0, length: UInt32(blockLength), flags: parent)
    }

    private static func words(_ bytes: ArraySlice<UInt8>) -> [UInt32] {
        var words = [UInt32](repeating: 0, count: 16)
        for (offset, byte) in bytes.enumerated() {
            words[offset / 4] |= UInt32(byte) << (8 * UInt32(offset % 4))
        }
        return words
    }

    private static func compress(_ value: [UInt32], _ block: [UInt32], _ counter: UInt64, _ length: UInt32, _ flags: UInt32) -> [UInt32] {
        var state = SIMD16<UInt32>(
            value[0], value[1], value[2], value[3], value[4], value[5], value[6], value[7],
            iv[0], iv[1], iv[2], iv[3], UInt32(truncatingIfNeeded: counter), UInt32(truncatingIfNeeded: counter >> 32), length, flags
        )
        var message = SIMD16<UInt32>(block)
        for round in 0..<7 {
            mix(&state, 0, 4, 8, 12, message[0], message[1])
            mix(&state, 1, 5, 9, 13, message[2], message[3])
            mix(&state, 2, 6, 10, 14, message[4], message[5])
            mix(&state, 3, 7, 11, 15, message[6], message[7])
            mix(&state, 0, 5, 10, 15, message[8], message[9])
            mix(&state, 1, 6, 11, 12, message[10], message[11])
            mix(&state, 2, 7, 8, 13, message[12], message[13])
            mix(&state, 3, 4, 9, 14, message[14], message[15])
            if round < 6 {
                var next = SIMD16<UInt32>()
                for index in 0..<16 { next[index] = message[permutation[index]] }
                message = next
            }
        }
        for index in 0..<8 {
            state[index] ^= state[index + 8]
            state[index + 8] ^= value[index]
        }
        return (0..<16).map { state[$0] }
    }

    private static func mix(_ state: inout SIMD16<UInt32>, _ a: Int, _ b: Int, _ c: Int, _ d: Int, _ x: UInt32, _ y: UInt32) {
        state[a] = state[a] &+ state[b] &+ x
        state[d] = rotate(state[d] ^ state[a], 16)
        state[c] = state[c] &+ state[d]
        state[b] = rotate(state[b] ^ state[c], 12)
        state[a] = state[a] &+ state[b] &+ y
        state[d] = rotate(state[d] ^ state[a], 8)
        state[c] = state[c] &+ state[d]
        state[b] = rotate(state[b] ^ state[c], 7)
    }

    private static func rotate(_ word: UInt32, _ count: UInt32) -> UInt32 {
        word >> count | word << (32 - count)
    }
}
