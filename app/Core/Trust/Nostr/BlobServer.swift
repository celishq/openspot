import Foundation

public protocol BlobServer: Sendable {
    func has(_ sha256: String) async throws -> Bool
    func blob(_ sha256: String) async throws -> Data?
    func upload(_ blobs: [Data], by key: AccountKey) async throws
}
