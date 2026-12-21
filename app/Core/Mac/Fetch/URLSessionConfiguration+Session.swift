import Foundation

extension URLSessionConfiguration {
    public func withSession<Value>(isolation: isolated (any Actor)? = #isolation, _ work: (URLSession) async throws -> Value) async rethrows -> Value {
        let session = URLSession(configuration: self)
        defer { session.finishTasksAndInvalidate() }
        return try await work(session)
    }
}
