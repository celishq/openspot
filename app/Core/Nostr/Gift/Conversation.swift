import CryptoKit
import Foundation
import P256K

struct Conversation {
    private static let version: UInt8 = 2
    private static let long = 65_536

    let key: Data

    init(key: Data) {
        self.key = key
    }

    init(secret: Data, publicKey: String) throws {
        guard let other = Data(hex: publicKey), other.count == 32 else { throw SpotError.fault("\(publicKey) is not a public key.") }
        let shared = try P256K.KeyAgreement.PrivateKey(dataRepresentation: secret)
            .sharedSecretFromKeyAgreement(with: P256K.KeyAgreement.PublicKey(dataRepresentation: Data([2]) + other))
            .withUnsafeBytes { Data($0.dropFirst()) }
        key = Data(HKDF<CryptoKit.SHA256>.extract(inputKeyMaterial: SymmetricKey(data: shared), salt: Data("nip44-v2".utf8)))
    }

    func lock(_ text: String) throws -> String {
        try lock(text, nonce: SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) })
    }

    func lock(_ text: String, nonce: Data) throws -> String {
        let keys = keys(for: nonce)
        let locked = try keys.stream.applied(to: Self.padded(Data(text.utf8)))
        let sum = HMAC<CryptoKit.SHA256>.authenticationCode(for: nonce + locked, using: keys.sum)
        return (Data([Self.version]) + nonce + locked + Data(sum)).base64EncodedString()
    }

    func open(_ payload: String) throws -> String {
        guard !payload.hasPrefix("#") else { throw SpotError.fault("The payload has an unknown version.") }
        guard let data = Data(base64Encoded: payload), data.count >= 99 else { throw SpotError.fault("The payload is not one of NIP-44.") }
        guard data[0] == Self.version else { throw SpotError.fault("The payload has an unknown version.") }
        let nonce = Data(data[1..<33])
        let locked = Data(data[33..<(data.count - 32)])
        let keys = keys(for: nonce)
        guard HMAC<CryptoKit.SHA256>.isValidAuthenticationCode(data.suffix(32), authenticating: nonce + locked, using: keys.sum) else {
            throw SpotError.fault("The payload was changed, or is for another key.")
        }
        guard let text = String(data: try Self.unpadded(keys.stream.applied(to: locked)), encoding: .utf8) else { throw SpotError.fault("The payload holds no text.") }
        return text
    }

    static func paddedLength(of length: Int) -> Int {
        guard length > 32 else { return 32 }
        let power = 1 << (Int.bitWidth - (length - 1).leadingZeroBitCount)
        let chunk = power <= 256 ? 32 : power / 8
        return chunk * ((length - 1) / chunk + 1)
    }

    private func keys(for nonce: Data) -> (stream: KeyStream, sum: SymmetricKey) {
        let all = HKDF<CryptoKit.SHA256>.expand(pseudoRandomKey: key, info: nonce, outputByteCount: 76).withUnsafeBytes { Data($0) }
        return (KeyStream(key: Data(all[0..<32]), nonce: Data(all[32..<44])), SymmetricKey(data: all[44..<76]))
    }

    private static func padded(_ text: Data) throws -> Data {
        guard !text.isEmpty else { throw SpotError.fault("The text is empty.") }
        let length = text.count < long ? bytes(of: UInt16(text.count)) : bytes(of: UInt16(0)) + bytes(of: UInt32(text.count))
        return length + text + Data(count: paddedLength(of: text.count) - text.count)
    }

    private static func unpadded(_ data: Data) throws -> Data {
        let short = number(data.prefix(2))
        let start = short == 0 ? 6 : 2
        let length = short == 0 ? number(data.dropFirst(2).prefix(4)) : short
        guard short > 0 || length >= long, data.count == start + paddedLength(of: length) else { throw SpotError.fault("The padding of the payload is wrong.") }
        return data.dropFirst(start).prefix(length)
    }

    private static func number(_ data: Data) -> Int {
        data.reduce(0) { $0 << 8 | Int($1) }
    }

    private static func bytes(of number: some FixedWidthInteger) -> Data {
        withUnsafeBytes(of: number.bigEndian) { Data($0) }
    }
}
