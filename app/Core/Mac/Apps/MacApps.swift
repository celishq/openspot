import Foundation

public protocol MacApps: Sendable {
    func list() async throws -> [MacApp]
    func front() async -> MacApp?
    func name(of id: String) -> String?
    func place(of id: String) -> String?
    func quit(_ id: String) async throws
}
