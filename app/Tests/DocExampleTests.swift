import XCTest
@testable import OpenspotCore

final class DocExampleTests: RepoSpotsCase {
    private let runnable: Set<String> = ["sh", "js", "swift"]

    private func docs() throws -> [RepoDoc] {
        try RepoDoc.all().filter { ["SPOTS.md", "MANUAL.md"].contains($0.path) || $0.path.hasPrefix("app/Help/") || $0.path.hasPrefix("docs/") }
    }

    private func syntaxFault(of file: URL) throws -> String? {
        let check = Process()
        let errors = Pipe()
        check.executableURL = URL(fileURLWithPath: "/bin/sh")
        check.arguments = ["-n", file.path]
        check.standardError = errors
        try check.run()
        check.waitUntilExit()
        let text = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        return check.terminationStatus == 0 ? nil : text
    }

    private func described(_ text: String, of language: String) throws -> Manifest {
        let manifest = Manifest(text: text, folder: "example.spot")
        return try manifest.script(Self.main(of: manifest, language: language))
    }

    private static func main(of manifest: Manifest, language: String) -> String {
        manifest.main ?? "example.\(language)"
    }

    func testEachPartOfAnExampleIsCutWordForWordFromAWholeSpotOnItsPage() throws {
        let trimmed: (String) -> [String] = { $0.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) } }
        for doc in try docs() {
            let wholes = doc.fences.filter { $0.text.hasPrefix("#!") || $0.language == "js" }.map { trimmed($0.text) }
            for (index, fence) in doc.fences.enumerated() where fence.language.hasSuffix(" part") {
                let part = trimmed(fence.text)
                let found = wholes.contains { whole in
                    whole.count >= part.count && (0...(whole.count - part.count)).contains { Array(whole[$0..<($0 + part.count)]) == part }
                }
                XCTAssertTrue(found, "\(doc.path), example \(index + 1) is a part that no whole spot on its page holds, line for line.")
            }
        }
    }

    func testEachRunnableExampleOfTheDocsRunsInAFolderOfItsOwnWithTheManifestBeforeIt() async throws {
        try await withPrivateHome { home in
            var ran = 0
            for doc in try docs() {
                let fences = doc.fences
                for (index, fence) in fences.enumerated() where runnable.contains(fence.language) {
                    let place = "\(doc.path), example \(index + 1)"
                    let before = index > 0 && fences[index - 1].language == "toml" ? fences[index - 1].text : nil
                    if fence.language == "swift", !fence.text.hasPrefix("#!") {
                        let spot = fences[..<index].lastIndex { runnable.contains($0.language) && ($0.language != "swift" || $0.text.hasPrefix("#!")) }
                        let named = spot.flatMap { $0 > 0 && fences[$0 - 1].language == "toml" ? try? described(fences[$0 - 1].text, of: fences[$0].language) : nil }
                        XCTAssertNotNil(named?.views.first, "\(place) is Swift that no view of the spot.toml before the example above it names. Make it a view, or mark it norun after its language.")
                        continue
                    }
                    let isSpot = fence.text.hasPrefix("#!") || fence.language == "js"
                    if !isSpot {
                        let lines = fence.text.split(separator: "\n").filter { !$0.isEmpty }
                        XCTAssertTrue(fence.language == "sh" && lines.allSatisfy { $0.hasPrefix("openspot ") }, "\(place) is neither a spot nor openspot commands. Mark it norun after its language.")
                        continue
                    }
                    guard let before else {
                        XCTFail("\(place) is a spot with no toml fence of its spot.toml right before it.")
                        continue
                    }
                    let folder = home.appendingPathComponent("example-\(doc.path.replacingOccurrences(of: "/", with: "-"))-\(index)")
                    let file = folder.appendingPathComponent("example.spot/\(Self.main(of: Manifest(text: before, folder: "example.spot"), language: fence.language))")
                    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try before.naming(main: file.lastPathComponent).write(to: file.deletingLastPathComponent().appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
                    if fence.language == "js" {
                        try fence.text.write(to: file, atomically: true, encoding: .utf8)
                    } else {
                        try fence.text.writeScript(to: file)
                        if fence.language == "sh" { XCTAssertNil(try syntaxFault(of: file), place) }
                    }
                    let manifest = try described(before, of: fence.language)
                    if let view = manifest.views.first {
                        let source = fences[(index + 1)...].first { $0.language == "swift" }
                        XCTAssertNotNil(source, "\(place) names the view \(view), and no Swift example follows it")
                        try source?.text.write(to: file.deletingLastPathComponent().appendingPathComponent(view), atomically: true, encoding: .utf8)
                    }

                    let faults = await SpotCheck(folder: SpotsFolder(url: folder), views: ViewLibrary(cache: home.appendingPathComponent("views")), environment: TestEnvironment.values).faults()
                    XCTAssertEqual(faults, [], place)

                    guard let spot = try SpotsFolder(url: folder).scan().spots.first(where: { $0.id == "example" }) else {
                        XCTFail("\(place) does not load")
                        continue
                    }
                    if !spot.triggers.shows {
                        let calls = spot.commands.map(\.id) + spot.offeredActions.map(\.action.id)
                        for call in calls.isEmpty ? ["open"] : calls {
                            do {
                                try await spot.perform(call, timeout: 60)
                            } catch {
                                XCTFail("\(place) fails its call \(call): \(error)")
                            }
                        }
                    }
                    ran += 1
                }
            }
            XCTAssertGreaterThan(ran, 0)
        }
    }
}
