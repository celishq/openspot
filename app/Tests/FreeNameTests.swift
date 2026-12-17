import Foundation
import XCTest
@testable import OpenspotCore

final class FreeNameTests: XCTestCase {
    func testAFreeBaseIsKeptAndATakenOneTakesTheFirstFreeNumber() {
        XCTAssertEqual(FreeName("New Look").first { ["Openspot"].contains($0) }, "New Look")
        XCTAssertEqual(FreeName("New Look").first { ["New Look", "New Look 2"].contains($0) }, "New Look 3")
    }

    func testANumberedNameCountsFromItsStem() {
        let taken = ["Fur 2"]
        XCTAssertEqual(FreeName("Fur 2", stem: "Fur").first { taken.contains($0) }, "Fur 3")
    }

    func testANameThatAlwaysCountsStartsAtItsFirstNumber() {
        XCTAssertEqual(FreeName("Skin", from: 1).first { _ in false }, "Skin 1")
        XCTAssertEqual(FreeName("Skin", from: 1).first { $0 == "Skin 1" }, "Skin 2")
    }

    func testASpotTakesAHyphenAndItsNumber() {
        XCTAssertEqual(FreeName("calc", from: 2, joined: "-").first { $0 == "calc-2" }, "calc-3")
    }

    func testNoOtherFileOfCoreCountsAFreeNameByHand() throws {
        let core = Repo.root.appendingPathComponent("app/Core")
        let files = FileManager.default.enumerator(at: core, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        let counting = try NSRegularExpression(pattern: #"\\\(\w+\) \\\((count|number)\)|\(2\.\.\.\)\.lazy"#)
        let found = try files.filter { $0.pathExtension == "swift" && $0.lastPathComponent != "FreeName.swift" }.filter { file in
            let text = try String(contentsOf: file, encoding: .utf8)
            return counting.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
        }.map(\.lastPathComponent)
        XCTAssertEqual(found, [])
    }
}
