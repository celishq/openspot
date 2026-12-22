import XCTest
@testable import OpenspotCore

final class SpotProofVectorTests: XCTestCase {
    private let vectors = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Vectors")

    private func files(_ count: String) -> [Release.File] {
        [
            Release.File(path: "cups.sh", contents: Data("#!/bin/sh\necho \(count) cups\n".utf8), isExecutable: true),
            Release.File(path: "spot.toml", contents: Data("id = \"k3j9q2m8x7\"\ntitle = \"Cups\"\nshare = [\"cups.sh\"]\n".utf8), isExecutable: false)
        ]
    }

    func testTheVectorProofOfARotationAndAForkPassesAndNamesItsParts() throws {
        let text = try String(contentsOf: vectors.appendingPathComponent("proof.jsonl"), encoding: .utf8)
        let proof = try SpotProof(text: text)

        try proof.check(files("3"))

        XCTAssertEqual(proof.text, text)
        XCTAssertEqual(proof.accounts.map(\.keys.count), [2, 1])
        XCTAssertEqual(proof.accounts[0].id, "5e297f06b331235ea62f9854d099835e0725e09a0e12fae0c9135b7ea62ccd51")
        XCTAssertEqual(proof.owner.id, proof.accounts[1].id)
        XCTAssertEqual(proof.author.name, "@bob·\(proof.accounts[1].suffix)")
        XCTAssertEqual(proof.fork?.handle, "alice")
        XCTAssertEqual(proof.fork?.version, 2)
        XCTAssertEqual(proof.version, 3)
        XCTAssertEqual(files("3").map(\.hash), [FileHash.name(of: Data("#!/bin/sh\necho 3 cups\n".utf8)), FileHash.name(of: Data("id = \"k3j9q2m8x7\"\ntitle = \"Cups\"\nshare = [\"cups.sh\"]\n".utf8))])
    }

    func testEachVectorOfAuthorsNamesTheOwnerAndTheAuthorsThatItSays() throws {
        struct Vector: Decodable {
            let name, proof, owner: String
            let named: [String]
        }
        let lines = try String(contentsOf: vectors.appendingPathComponent("authors.jsonl"), encoding: .utf8).split(separator: "\n")
        let found = try lines.map { try JSONDecoder().decode(Vector.self, from: Data($0.utf8)) }

        XCTAssertEqual(found.count, 7)
        for vector in found {
            let proof = try SpotProof(text: vector.proof)
            XCTAssertEqual(proof.owner.id, vector.owner, vector.name)
            XCTAssertEqual(proof.named, vector.named, vector.name)
        }
    }

    func testEachLineOfTheVectorProofChangedByOneCharacterFails() throws {
        let lines = try String(contentsOf: vectors.appendingPathComponent("proof.jsonl"), encoding: .utf8).split(separator: "\n").map(String.init)
        for index in lines.indices {
            var changed = lines
            changed[index] = changed[index].replacingOccurrences(of: "\"sig\":\"", with: "\"sig\":\"0")
            XCTAssertThrowsError(try SpotProof(text: changed.joined(separator: "\n")).check(files("3")), "line \(index + 1)")
        }
    }
}
