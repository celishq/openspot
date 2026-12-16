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
}
