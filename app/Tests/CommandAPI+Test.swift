import XCTest
@testable import OpenspotCore

extension CommandAPI {
    @MainActor
    func answer(to request: CommandRequest) async throws -> CommandAnswer {
        let parsed = admit(try XCTUnwrap(call(of: request)), request: request)
        let work = try XCTUnwrap(work(for: parsed, request: request))
        return await work()
    }
}
