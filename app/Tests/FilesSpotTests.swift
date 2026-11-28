import XCTest
@testable import OpenspotCore

final class FilesSpotTests: RepoSpotsCase {
    func testReturnOnFilesOpensItsSheet() throws {
        let files = try XCTUnwrap(try scan.spots.first { $0.id == "files" })

        XCTAssertEqual(files.mainAct, .sheet)
    }
}
