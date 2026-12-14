import Foundation

public protocol MacLinks: Sendable {
    func read(_ url: URL, wait: TimeInterval, icon: Bool) async throws -> LinkPage
}
