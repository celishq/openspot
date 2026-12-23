import CommonCrypto
import CryptoKit
import Foundation
import P256K

public struct AccountKey: Equatable, Sendable {
    private static let hardened: UInt32 = 1 << 31

    public let words: [String]?
    public let index: Int
    public let publicKey: String
    private let secret: Data

    public static func make() throws -> AccountKey {
        var entropy = Data(count: 16)
        let status = entropy.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        guard status == errSecSuccess else { throw SpotError.fault("Openspot cannot make a key, because the Mac gave no random bytes.") }
        return try AccountKey(words: Self.words(of: entropy))
    }

    public init(words: [String], index: Int = 0) throws {
        let words = words.map { $0.lowercased() }
        guard words.count == 12 else { throw SpotError.fault("An account key has 12 words, and this has \(words.count).") }
        var bits: [Bool] = []
        for word in words {
            guard let position = AccountWords.all.firstIndex(of: word) else { throw SpotError.fault("\(word) is not a word of an account key.") }
            for bit in 0..<11 { bits.append(position >> (10 - bit) & 1 == 1) }
        }
        let entropy = Data(stride(from: 0, to: 128, by: 8).map { UInt8(Self.number(bits[$0..<$0 + 8])) })
        guard Self.number(bits[128...]) == Self.checksum(of: entropy) else {
            throw SpotError.fault("These words are not an account key: one of them is wrong.")
        }
        try self.init(words: words, index: index, secret: Self.secret(of: Self.seed(of: words.joined(separator: " ")), index: index))
    }

    public init(nsec: String) throws {
        guard let secret = Bech32.decode(nsec.trimmingCharacters(in: .whitespacesAndNewlines), prefix: "nsec"), secret.count == 32 else {
            throw SpotError.fault("This is not an nsec.")
        }
        try self.init(words: nil, index: 0, secret: secret)
    }

    static func random() throws -> AccountKey {
        try AccountKey(words: nil, index: 0, secret: SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) })
    }

    private init(words: [String]?, index: Int, secret: Data) throws {
        publicKey = Data(try P256K.Schnorr.PrivateKey(dataRepresentation: secret).xonly.bytes).hex
        self.words = words
        self.index = index
        self.secret = secret
    }

    static let shortSide = 5

    public static func short(_ npub: String) -> String {
        let data = npub.firstIndex(of: "1").map { npub.index(after: $0) } ?? npub.startIndex
        return "\(npub[..<data])\(npub[data...].prefix(shortSide))…\(npub[data...].suffix(shortSide))"
    }

    public var npub: String {
        Self.npub(of: publicKey)
    }

    static func npub(of publicKey: String) -> String {
        Bech32.encode("npub", Data(hex: publicKey) ?? Data())
    }

    public var nsec: String {
        Bech32.encode("nsec", secret)
    }

    public func sign(_ digest: Data, isRepeatable: Bool = false) throws -> Data {
        var message = Array(digest)
        var random = [UInt8](repeating: 0, count: 32)
        if !isRepeatable { _ = SecRandomCopyBytes(kSecRandomDefault, 32, &random) }
        return try P256K.Schnorr.PrivateKey(dataRepresentation: secret).signature(message: &message, auxiliaryRand: &random, strict: true).dataRepresentation
    }

    func conversation(with publicKey: String) throws -> Conversation {
        try Conversation(secret: secret, publicKey: publicKey)
    }

    public static func isValid(_ signature: Data, of digest: Data, by publicKey: String) -> Bool {
        guard let key = Data(hex: publicKey), key.count == 32, signature.count == 64,
              let parsed = try? P256K.Schnorr.SchnorrSignature(dataRepresentation: signature) else { return false }
        var message = Array(digest)
        return P256K.Schnorr.XonlyKey(dataRepresentation: key).isValid(parsed, for: &message)
    }

    static func words(of entropy: Data) -> [String] {
        let check = checksum(of: entropy)
        var bits: [Bool] = []
        for byte in entropy {
            for bit in 0..<8 { bits.append(byte >> (7 - bit) & 1 == 1) }
        }
        for bit in 0..<4 { bits.append(check >> (3 - bit) & 1 == 1) }
        return stride(from: 0, to: 132, by: 11).map { AccountWords.all[Int(number(bits[$0..<$0 + 11]))] }
    }

    private static func checksum(of entropy: Data) -> UInt16 {
        UInt16(Array(CryptoKit.SHA256.hash(data: entropy))[0] >> 4)
    }

    private static func number(_ bits: ArraySlice<Bool>) -> UInt16 {
        bits.reduce(UInt16(0)) { $0 << 1 | ($1 ? 1 : 0) }
    }

    private static func seed(of phrase: String) throws -> Data {
        let password = Array(phrase.decomposedStringWithCompatibilityMapping.utf8).map { Int8(bitPattern: $0) }
        let salt = Array("mnemonic".utf8)
        var seed = [UInt8](repeating: 0, count: 64)
        let status = CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), password, password.count, salt, salt.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA512), 2048, &seed, seed.count)
        guard status == kCCSuccess else { throw SpotError.fault("Openspot cannot make the key of these words.") }
        return Data(seed)
    }

    public func next() throws -> AccountKey {
        guard let words else { throw SpotError.fault("A key without its words has no next key.") }
        return try AccountKey(words: words, index: index + 1)
    }

    public var account: String? {
        words.flatMap { try? AccountChain.derive(from: $0, through: index).id }
    }

    public var publicKeyHash: String {
        Self.hash(of: publicKey)
    }

    static func hash(of publicKey: String) -> String {
        Data(CryptoKit.SHA256.hash(data: Data(hex: publicKey) ?? Data())).hex
    }

    private static func secret(of seed: Data, index account: Int) throws -> Data {
        var node = Data(HMAC<SHA512>.authenticationCode(for: seed, using: SymmetricKey(data: Data("Bitcoin seed".utf8))))
        for index in [44 | hardened, 1237 | hardened, UInt32(account) | hardened, 0, 0] {
            let key = Data(node.prefix(32))
            let parent = try P256K.Signing.PrivateKey(dataRepresentation: key)
            let head = index >= hardened ? Data([0]) + key : parent.publicKey.dataRepresentation
            let mixed = Data(HMAC<SHA512>.authenticationCode(for: head + withUnsafeBytes(of: index.bigEndian) { Data($0) }, using: SymmetricKey(data: Data(node.suffix(32)))))
            node = try parent.add(Array(mixed.prefix(32))).dataRepresentation + Data(mixed.suffix(32))
        }
        return Data(node.prefix(32))
    }

    public static func == (lhs: AccountKey, rhs: AccountKey) -> Bool {
        lhs.secret == rhs.secret
    }
}
