import Foundation

public protocol MacAccesses: Sendable {
    func status(of access: MacAccess) async -> AccessStatus
    func ask(for access: MacAccess) async -> Bool
}

extension MacAccesses {
    public func ask(for access: MacAccess) async -> Bool {
        false
    }
}
