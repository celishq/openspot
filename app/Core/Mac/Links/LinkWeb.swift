import Foundation

public protocol LinkWeb: Sendable {
    func preview(of url: URL, wait: TimeInterval) async throws -> LinkPage
    func head(of url: URL, wait: TimeInterval) async throws -> PageHead
    func picture(at url: URL, wait: TimeInterval) async throws -> Data?
}
