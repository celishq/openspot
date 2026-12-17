import XCTest
@testable import OpenspotCore

final class ZipFileTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = try temporaryFolder()
    }

    private func zip(_ files: [String: Data], executable: Set<String> = []) async throws -> URL {
        let place = folder.appendingPathComponent("files", isDirectory: true)
        for (path, contents) in files {
            let url = place.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try contents.write(to: url)
            if executable.contains(path) { try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path) }
        }
        let zip = folder.appendingPathComponent("files.zip")
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-c", "-k", "--sequesterRsrc", place.path, zip.path])
        return zip
    }

    func testItReadsEachFileWithItsBytesAndItsMark() async throws {
        let long = Data((0..<300_000).map { UInt8(truncatingIfNeeded: $0 &* $0 >> 7) })
        let files = ["a.sh": Data("#!/bin/sh\n".utf8), "deep/крапка.txt": Data(), "deep/long": long]

        let url = try await zip(files, executable: ["a.sh"])
        let zip = try XCTUnwrap(ZipFile(contentsOf: url))
        let read = try zip.entries.filter { !$0.isFolder }.map { ($0.path.precomposedStringWithCanonicalMapping, try zip.contents(of: $0)) }

        XCTAssertEqual(Dictionary(uniqueKeysWithValues: read), files)
        XCTAssertEqual(zip.entries.filter { $0.isExecutable && !$0.isFolder }.map(\.path), ["a.sh"])
        XCTAssertEqual(zip.size, files.values.reduce(0) { $0 + $1.count })
    }

    func testAChangedByteIsRefused() async throws {
        let url = try await zip(["long": Data(repeating: 7, count: 9000) + Data("end".utf8)])
        let whole = try XCTUnwrap(ZipFile(contentsOf: url))
        let entry = try XCTUnwrap(whole.entries.first { !$0.isFolder })
        var data = try Data(contentsOf: url)
        data[try XCTUnwrap(data.range(of: Data([0x50, 0x4B, 0x07, 0x08]))).lowerBound - 3] ^= 0xFF
        try data.write(to: url)

        XCTAssertThrowsError(try ZipFile(contentsOf: url)?.contents(of: entry))
    }

    func testACutFileIsRefusedAndAnotherKindIsNoZip() async throws {
        let url = try await zip(["a": Data("one".utf8)])
        let data = try Data(contentsOf: url)
        let cut = folder.appendingPathComponent("cut.zip")
        let text = folder.appendingPathComponent("text.zip")
        try data.prefix(data.count - 30).write(to: cut)
        try Data("one".utf8).write(to: text)

        XCTAssertThrowsError(try ZipFile(contentsOf: cut))
        XCTAssertNil(try ZipFile(contentsOf: text))
    }

    func testAFileThatUnpacksToMoreThanItSaysIsRefused() async throws {
        let url = try await zip(["zeros": Data(count: 5_000_000)])
        var data = try Data(contentsOf: url)
        let listed = try XCTUnwrap(data.range(of: Data([0x50, 0x4B, 0x01, 0x02])))
        data.replaceSubrange(listed.lowerBound + 24..<listed.lowerBound + 28, with: [1, 0, 0, 0])
        try data.write(to: url)

        let zip = try XCTUnwrap(ZipFile(contentsOf: url))

        XCTAssertEqual(zip.size, 1)
        XCTAssertThrowsError(try zip.contents(of: zip.entries[0]))
    }

    private func edited(_ names: [String], _ edit: (inout Data, Range<Data.Index>) -> Void) async throws -> URL {
        let url = try await zip(Dictionary(uniqueKeysWithValues: names.map { ($0, Data("one".utf8)) }))
        var data = try Data(contentsOf: url)
        edit(&data, try XCTUnwrap(data.range(of: Data([0x50, 0x4B, 0x01, 0x02]))))
        try data.write(to: url)
        return url
    }

    func testANameOfAnOldZipIsReadInItsOwnLetters() async throws {
        let url = try await edited(["cafe.sh"]) { data, listed in data[listed.lowerBound + 46 + 3] = 0x82 }

        XCTAssertEqual(try ZipFile(contentsOf: url)?.entries.map(\.path), ["café.sh"])
    }

    private func bytes(_ fields: (value: Int, count: Int)...) -> Data {
        Data(fields.flatMap { field in (0..<field.count).map { UInt8(truncatingIfNeeded: field.value >> (8 * min($0, 7))) } })
    }

    func testAZipThatSaysItsSizesInTheWideFormIsRead() async throws {
        let url = folder.appendingPathComponent("wide.zip")
        let contents = Data("one".utf8), name = Data("a".utf8)
        let sum = 0x7A6C_86F1, start = 0x0403_4B50, listed = 0x0201_4B50, unknown = 0xFFFF_FFFF
        var data = bytes((start, 4), (45, 2), (0, 8), (sum, 4), (3, 4), (3, 4), (1, 2), (0, 2))
        data += name + contents
        let list = data.count
        data += bytes((listed, 4), (45, 2), (45, 2), (0, 8), (sum, 4), (unknown, 4), (unknown, 4), (1, 2), (28, 2), (0, 10), (unknown, 4))
        data += name
        data += bytes((1, 2), (24, 2), (3, 8), (3, 8), (0, 8))
        let wide = data.count
        data += bytes((0x0606_4B50, 4), (44, 8), (45, 2), (45, 2), (0, 8), (1, 8), (1, 8), (wide - list, 8), (list, 8))
        data += bytes((0x0706_4B50, 4), (0, 4), (wide, 8), (1, 4))
        data += bytes((0x0605_4B50, 4), (0, 4), (0xFFFF, 2), (0xFFFF, 2), (unknown, 4), (unknown, 4), (0, 2))
        try data.write(to: url)

        let zip = try XCTUnwrap(ZipFile(contentsOf: url))

        XCTAssertEqual(zip.size, 3)
        XCTAssertEqual(try zip.contents(of: zip.entries[0]), contents)
    }

    func testAPathTooLongForTheDiskIsRefused() throws {
        let url = folder.appendingPathComponent("deep.zip")
        let name = Data(String(repeating: "a/", count: 600).utf8) + Data("x".utf8)
        var data = bytes((0x0403_4B50, 4), (0, 22), (name.count, 2), (0, 2))
        data += name
        let list = data.count
        data += bytes((0x0201_4B50, 4), (0, 24), (name.count, 2), (0, 16))
        data += name
        data += bytes((0x0605_4B50, 4), (0, 4), (1, 2), (1, 2), (data.count - list, 4), (list, 4), (0, 2))
        try data.write(to: url)

        XCTAssertThrowsError(try ZipFile(contentsOf: url))
    }

    func testEntriesThatClaimMoreThanTheFileHoldsAreRefused() async throws {
        let url = try await edited(["a", "b"]) { data, listed in
            let size = UInt32(data.count - 10).littleEndian
            var next: Range<Data.Index>? = listed
            while let entry = next {
                data.replaceSubrange(entry.lowerBound + 20..<entry.lowerBound + 24, with: withUnsafeBytes(of: size) { Data($0) })
                next = data.range(of: Data([0x50, 0x4B, 0x01, 0x02]), in: entry.upperBound..<data.count)
            }
        }

        XCTAssertThrowsError(try ZipFile(contentsOf: url))
    }

    func testTheSystemsToolsOpenWhatItWritesWithEachByteMarkAndName() async throws {
        let files = [
            SpotPackage.File(path: "a.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "deep/крапка.txt", isExecutable: false, contents: Data()),
            SpotPackage.File(path: "deep/zeros", isExecutable: false, contents: Data(count: 400_000))
        ]
        let url = folder.appendingPathComponent("made.zip")
        try ZipFile.data(of: files).write(to: url)
        let unzip = folder.appendingPathComponent("unzip", isDirectory: true), ditto = folder.appendingPathComponent("ditto", isDirectory: true)

        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/unzip"), arguments: ["-q", url.path, "-d", unzip.path])
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-x", "-k", url.path, ditto.path])

        for place in [unzip, ditto] {
            for file in files {
                let made = place.appendingPathComponent(file.path)
                XCTAssertEqual(try Data(contentsOf: made), file.contents, made.path)
                XCTAssertEqual(FileManager.default.isProgram(atPath: made.path), file.isExecutable, made.path)
            }
        }
        XCTAssertLessThan(try Data(contentsOf: url).count, 5000)
    }

    func testMoreFilesThanAZipCanListAreRefused() {
        let files = (0...Int(UInt16.max)).map { SpotPackage.File(path: "\($0)", isExecutable: false, contents: Data()) }

        XCTAssertThrowsError(try ZipFile.data(of: files)) { XCTAssertEqual(($0 as? SpotError)?.reason, "This spot holds too many files for one file.") }
    }
}
