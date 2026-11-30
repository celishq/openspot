import Foundation

extension SpotsModel {
    func release(_ package: SpotPackage, by key: AccountKey, handle: String? = nil) async throws -> SpotPackage {
        let spots = folder.url
        return try await Task.detached(priority: .userInitiated) { try await package.release(by: key, handle: handle, keepingLogIn: spots) }.value
    }

    @discardableResult
    public func openSpot(_ id: String) -> Bool {
        asOnePress { open(id) }
    }

    public func hasSettings(ofSpot id: String) -> Bool {
        entries.first { $0.id == id && $0.item == nil }.map(hasSettings) ?? false
    }

    @discardableResult
    public func openSettings(ofSpot id: String) -> Bool {
        asOnePress { openSettings(at: .spotOf(id)) }
    }

    @discardableResult
    public func removeSpot(_ id: String) -> Bool {
        asOnePress { act(.delete, on: id) }
    }

    public func isOwnSpot(_ id: String) -> Bool {
        entries.contains { $0.id == id && $0.item == nil && origin(of: $0.spot) == .mine }
    }

    func accountKey() async throws -> AccountKey? {
        let account = Account(store: files.account, allows: { [weak self] reason in await self?.allows(reason) ?? false })
        return try await Task.detached(priority: .userInitiated, operation: { try await account.signing() }).value
    }

    func accountRecord() async -> AccountRecord? {
        let store = files.account
        return await Task.detached(priority: .userInitiated) { try? store.record() }.value
    }
}
