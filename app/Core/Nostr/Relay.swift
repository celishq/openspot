import Foundation

public protocol Relay: Sendable {
    func publish(_ event: NostrEvent) async throws
    func events(_ filter: RelayFilter, signedIn: RelaySignIn?) async throws -> [NostrEvent]
    func publish(signedIn: RelaySignIn, after filter: RelayFilter, _ event: @escaping @Sendable ([NostrEvent]) throws -> NostrEvent) async throws
}
