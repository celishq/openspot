import Foundation

public protocol MacApps: Sendable {
    func list() async throws -> [OpenApp]
    func quit(_ id: String) async throws
}
