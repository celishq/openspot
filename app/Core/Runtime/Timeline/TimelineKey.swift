import CryptoKit
import Foundation
import Security

public struct TimelineKey: Equatable, Sendable {
    private static let service = "dev.openspot.timeline"
    private static let account = "key"
    static let fileName = "timeline.key"
    let file: URL?

    static func standard(own: URL?) -> TimelineKey {
        TimelineKey(file: own?.appendingPathComponent(fileName))
    }

    func read() throws -> SymmetricKey {
        if let kept = try kept() { return SymmetricKey(data: kept) }
        let key = SymmetricKey(size: .bits256)
        try keep(key.withUnsafeBytes { Data($0) })
        return key
    }

    private func kept() throws -> Data? {
        if let file { return FileManager.default.fileExists(atPath: file.path) ? try Data(contentsOf: file) : nil }
        var result: CFTypeRef?
        let status = SecItemCopyMatching(Self.query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { _, new in new } as CFDictionary, &result)
        guard status != errSecItemNotFound else { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw Self.fault(status) }
        return data
    }

    private func keep(_ data: Data) throws {
        if let file {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
            return try data.write(to: file)
        }
        let status = SecItemAdd(Self.query.merging([kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { _, new in new } as CFDictionary, nil)
        guard status == errSecSuccess else { throw Self.fault(status) }
    }

    private static var query: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account]
    }

    private static func fault(_ status: OSStatus) -> SpotError {
        .fault("Openspot cannot reach the key of your Timeline in the Keychain. \(SecCopyErrorMessageString(status, nil) as String? ?? "Error \(status).")")
    }
}
