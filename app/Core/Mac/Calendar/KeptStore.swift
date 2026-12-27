import Foundation

final class KeptStore<Store>: @unchecked Sendable {
    private let lock = NSLock()
    private let make: @Sendable () throws -> Store
    private let access: @Sendable (Store) -> AccessStatus
    private var store: Store?

    init(_ make: @escaping @Sendable () throws -> Store, access: @escaping @Sendable (Store) -> AccessStatus) {
        self.make = make
        self.access = access
    }

    func open() throws -> Store {
        try lock.withLock {
            let store = try store ?? make()
            self.store = access(store) == .allowed ? store : nil
            return store
        }
    }
}
