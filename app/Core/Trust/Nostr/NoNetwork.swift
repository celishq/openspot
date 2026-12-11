import Foundation

struct NoNetwork: Relay, BlobServer {
    static let fault = StoreFault.unreachable("Openspot has no network here.")

    func publish(_ event: NostrEvent) async throws {
        throw Self.fault
    }

    func events(_ filter: RelayFilter, signedIn: RelaySignIn?) async throws -> [NostrEvent] {
        throw Self.fault
    }

    func has(_ sha256: String) async throws -> Bool {
        throw Self.fault
    }

    func blob(_ sha256: String) async throws -> Data? {
        throw Self.fault
    }

    func upload(_ blobs: [Data], by key: AccountKey) async throws {
        throw Self.fault
    }
}
