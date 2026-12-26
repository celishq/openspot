import Foundation

public protocol LinkWeb: Sendable {
    func preview(of url: URL, wait: TimeInterval) async throws -> LinkPage
    func head(of url: URL, wait: TimeInterval) async throws -> LinkPage
    func picture(at url: URL, wait: TimeInterval) async throws -> Data?
}
