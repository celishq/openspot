import XCTest
@testable import OpenspotCore

extension XCTestCase {
    @nonobjc func served(_ api: CommandAPI) -> CommandAPI {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-\(UUID().uuidString)", isDirectory: true)
        let socket = CommandSocket(folder: folder, api: api)
        addTeardownBlock {
            socket?.close()
            try? FileManager.default.removeItem(at: folder)
        }
        return api
    }
}
