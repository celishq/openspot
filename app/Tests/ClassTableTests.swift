import XCTest
@testable import OpenspotCore

final class ClassTableTests: XCTestCase {
    private static let steps = ["<s>": ["4", "inner", "section"], "<z>": ["4", "full", "px", "1/2"], "<n>": ["1", "12"], "<p>": ["5", "100"]]

    private func classes() throws -> [String] {
        let page = try RepoDoc("docs/reference/classes.md")
        return try ["Layout", "Space and size", "Words", "Fills, edges and corners"].flatMap { try page.table("Class", under: $0).codes(of: "Class") }
    }

    private func examples(of name: String) -> [String] {
        guard let step = Self.steps.first(where: { name.contains($0.key) }) else { return [name] }
        return step.value.map { name.replacingOccurrences(of: step.key, with: $0) }
    }

    func testEachListedClassIsOneThatAStyleReads() throws {
        XCTAssertEqual(try classes().flatMap { examples(of: $0) }.filter { !Style(classes: $0).unknown.isEmpty }, [])
    }

    func testEachClassThatAStyleReadsIsListed() throws {
        let source = try RepoDoc("app/Core/Spot/Tree/Style+Classes.swift").text
        let listed = try classes()
        let words = RepoDoc.matches(#"case "([^"]+)":"#, in: source).map { $0[1] }.filter { !["inner", "section"].contains($0) }
        let families = RepoDoc.matches(#"(?:after: |\()"([a-z]+-(?:[a-z]+-)?|bg-current/)""#, in: source).map { $0[1] }

        XCTAssertFalse(words.isEmpty || families.isEmpty)
        XCTAssertEqual(words.filter { !listed.contains($0) }, [])
        XCTAssertEqual(families.filter { family in !listed.contains { $0.hasPrefix(family + "<") } }, [])
    }

    func testTheTableOfPrefixesHoldsEachPrefixOnce() throws {
        let prefixes = try RepoDoc("docs/reference/classes.md").table("Prefix", under: "Prefixes").codes(of: "Prefix")

        XCTAssertEqual(prefixes.sorted(), Style.Variant.allCases.map { "\($0.rawValue):" }.sorted())
    }
}
