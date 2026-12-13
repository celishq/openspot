import XCTest
@testable import OpenspotCore

enum OptimizeSpot {
    static func build(into spots: URL) async throws -> URL {
        let copy = spots.appendingPathComponent("optimize.spot", isDirectory: true)
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("examples/optimize.spot"), to: copy)
        let build = try XCTUnwrap(SpotBuild(folder: copy))
        try await build.run()
        return build.program
    }
}
