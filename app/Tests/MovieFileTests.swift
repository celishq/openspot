import XCTest
@testable import OpenspotCore

final class MovieFileTests: XCTestCase {
    func testAMovieGivesTheSizeOfItsVideoTrackAfterItsSoundTrackAndItsData() throws {
        let file = try write(box("ftyp", Data("qt  ".utf8)) + box("mdat", Data(count: 5000)) + box("moov", box("trak", tkhd(width: 0, height: 0)) + box("trak", tkhd(width: 1920, height: 1080))))

        XCTAssertEqual(MovieFile(path: file).readSize(), CGSize(width: 1920, height: 1080))
    }

    func testAMovieTurnedAQuarterGivesItsSizeAsItShows() throws {
        let file = try write(box("moov", box("trak", tkhd(width: 1920, height: 1080, turned: true, version: 1))))

        XCTAssertEqual(MovieFile(path: file).readSize(), CGSize(width: 1080, height: 1920))
    }

    func testAFileWithNoVideoTrackGivesNoSize() throws {
        XCTAssertNil(MovieFile(path: try write(box("moov", box("trak", tkhd(width: 0, height: 0))))).readSize())
        XCTAssertNil(MovieFile(path: try write(Data("plain words".utf8))).readSize())
    }

    private func write(_ data: Data) throws -> String {
        let file = try temporaryFolder().appendingPathComponent("clip.mov")
        try data.write(to: file)
        return file.path
    }

    private func box(_ type: String, _ body: Data) -> Data {
        var size = UInt32(8 + body.count).bigEndian
        return Data(bytes: &size, count: 4) + Data(type.utf8) + body
    }

    private func tkhd(width: UInt32, height: UInt32, turned: Bool = false, version: UInt8 = 0) -> Data {
        func word(_ value: UInt32) -> Data {
            var big = value.bigEndian
            return Data(bytes: &big, count: 4)
        }
        let one: UInt32 = 0x0001_0000
        let minusOne = UInt32(bitPattern: -0x0001_0000)
        let matrix = turned ? [0, one, 0, minusOne, 0, 0, 0, 0, 0x4000_0000] : [one, 0, 0, 0, one, 0, 0, 0, 0x4000_0000]
        let times = Data(count: version == 1 ? 32 : 20)
        let body = Data([version, 0, 0, 7]) + times + Data(count: 16) + matrix.map(word).reduce(Data(), +) + word(width << 16) + word(height << 16)
        return box("tkhd", body)
    }
}
