import XCTest
@testable import OpenspotCore

final class FormPressTests: XCTestCase {
    func testEachShippedPressThatShowsAFormOrAPageKeepsThePanel() throws {
        var found: Set<String> = []
        for folder in Repo.spotFolders {
            for file in try sources(in: folder) {
                let text = try String(contentsOf: file, encoding: .utf8)
                let isShell = file.pathExtension == "sh"
                for name in isShell ? shellHandlers(in: text) : scriptHandlers(in: text) {
                    for button in buttons(name, in: text, isShell: isShell) {
                        found.insert("\(file.deletingPathExtension().lastPathComponent) \(name)")
                        XCTAssertNotNil(button.firstMatch(of: /close(=|: ?"?)false/), "\(folder)/\(file.lastPathComponent): the press of \(name) shows a form or a page, so it needs close=false: \(button)")
                    }
                }
            }
        }
        XCTAssertTrue(found.isSuperset(of: ["repos editor", "caffeinate start", "rss new", "wishes edit", "aliases new", "themes prompt"]), "\(found.sorted())")
    }

    private func sources(in folder: String) throws -> [URL] {
        let files = FileManager.default.enumerator(at: Repo.root.appendingPathComponent(folder), includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        return files.filter { ["sh", "js"].contains($0.pathExtension) && !$0.pathComponents.contains("tests") }
    }

    private func shellHandlers(in text: String) -> [String] {
        let forms = text.matches(of: /(?ms)^(\w+)\(\) \{$(.*?)^\}$/).filter { $0.2.contains("printf 'form=") || $0.2.contains("route push") }.map { String($0.1) }
        return text.matches(of: /(?ms)^ +([\w-]+)\*?\)(.*?);;/).filter { match in
            let body = String(match.2)
            return body.contains("printf 'form=") || body.contains("openspot route push") || forms.contains { body.firstMatch(of: try! Regex("(?m)^ *\($0)( |$)")) != nil }
        }.map { String($0.1) }
    }

    private func scriptHandlers(in text: String) -> [String] {
        text.matches(of: /(?ms)^  (?:async )?(\w+)\([^\n]*\) \{$(.*?)^  \},?$/).filter { $0.2.contains("route.push(") }.map { String($0.1) }
    }

    private func buttons(_ name: String, in text: String, isShell: Bool) -> [String] {
        let pattern = isShell ? "button=\(name)\\\\n(?:(?!\\\\n\\\\n)[^'])*" : "button: \"\(name)\"[^\\n]*"
        return text.matches(of: try! Regex(pattern)).map { String(text[$0.range]) }
    }
}
