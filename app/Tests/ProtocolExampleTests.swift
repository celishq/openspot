import XCTest
@testable import OpenspotCore

@MainActor
final class ProtocolExampleTests: SpotRunsCase {
    private struct Example {
        let stream: String
        let faults: [String]
        let drawn: String
    }

    private static let examples: [String: Example] = [
        "a byte order mark and a carriage return before each line feed": Example(
            stream: "\u{FEFF}frame=\r\nclass=gap-inner\r\n\r\ntext=a\r\nvalue=A\r\n",
            faults: [],
            drawn: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n"
        ),
        "a line of spaces, which ends no block": Example(
            stream: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n  \ntext=b\nvalue=B\n",
            faults: ["line 6"],
            drawn: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\ntext=b\nvalue=B\n"
        ),
        "a line without =": Example(
            stream: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\nnote\n",
            faults: ["line 6"],
            drawn: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n"
        ),
        "the three escapes and one that isn't": Example(
            stream: "frame=\nclass=gap-inner\n\ntext=a\nvalue=one\\\\two\n\ntext=b\nvalue=B\nclass=a\\tb\n",
            faults: ["line 9"],
            drawn: "frame=\nclass=gap-inner\n\ntext=a\nvalue=one\\\\two\n\ntext=b\nvalue=B\n"
        ),
        "an end inside a block, and one with no number": Example(
            stream: "frame=\nclass=gap-inner\n\ntext=a\nend=\nvalue=A\n",
            faults: [],
            drawn: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n"
        ),
        "a call number with a leading zero": Example(
            stream: "frame=\nend=00\nclass=gap-inner\n\ntext=a\nvalue=A\n",
            faults: ["line 2"],
            drawn: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n"
        ),
        "a frame that names two calls": Example(
            stream: "frame=\nend=0\nclass=gap-inner\n\ntext=a\nvalue=A\nend=1\n",
            faults: ["line 7"],
            drawn: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n"
        ),
        "an id that changes its kind in one frame": Example(
            stream: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n\nitem=a\ntitle=B\n",
            faults: ["line 7"],
            drawn: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n"
        ),
        "an id that changes its kind in a later frame": Example(
            stream: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n\ntext=b\nvalue=B\n---\nitem=a\ntitle=B\n\ntext=b\nvalue=C\n---\n",
            faults: ["frame 2, the block item=a"],
            drawn: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n\ntext=b\nvalue=C\n"
        ),
        "a list key in a later frame": Example(
            stream: "frame=\n\nitem=a\ntitle=A\nkeywords=x\nkeywords=y\n---\nitem=a\nkeywords=z\n---\n",
            faults: [],
            drawn: "frame=\n\nitem=a\ntitle=A\nkeywords=z\n"
        )
    ]

    private func shown(_ streams: [String: String]) async throws -> [String: Frame] {
        for (name, stream) in streams {
            try Data(stream.utf8).write(to: folder.appendingPathComponent("\(name).txt"))
            try script(name, "cat '\(path("\(name).txt"))'\ntouch '\(path("\(name).done"))'")
        }
        _ = try scanned()
        runs.take(panel: Set(streams.keys))
        runs.panelOpened()
        for name in streams.keys { runs.byID[name]?.show() }
        try await wait("the end of each show") {
            streams.keys.allSatisfy { self.exists("\($0).done") && self.runs.byID[$0]?.calls.isEmpty == true } && !self.runs.isShowing
        }
        return streams.keys.reduce(into: [:]) { $0[$1] = runs.byID[$1]?.lastAnswer }
    }

    private func grammarFaults(_ stream: String) -> [String] {
        FrameCheck.faults(ofSheet: stream).filter { $0.hasPrefix("line ") || $0.hasPrefix("frame ") }
    }

    func testOpenspotAndTheCheckReadEachExampleOfTheLinesTheSameWay() async throws {
        let named = Self.examples.sorted { $0.key < $1.key }.enumerated().map { (id: "example\($0.offset)", name: $0.element.key, example: $0.element.value) }
        let shown = try await shown(Dictionary(uniqueKeysWithValues: named.map { ($0.id, $0.example.stream) }))

        for (id, name, example) in named {
            let faults = grammarFaults(example.stream)
            XCTAssertEqual(faults.count, example.faults.count, "\(name): \(faults)")
            for (fault, start) in zip(faults, example.faults) {
                XCTAssertTrue(fault.hasPrefix(start + " "), "\(name): \(fault)")
            }
            XCTAssertEqual(grammarFaults(example.drawn), [], name)
            let drawn = Frame(text: example.drawn)
            XCTAssertEqual(shown[id]?.tree, drawn.tree, name)
            XCTAssertEqual(shown[id]?.items, drawn.items, name)
        }
    }

    func testEachFrameExampleOfTheProtocolHoldsNoFaultOfItsLines() throws {
        let fences = try RepoDoc("docs/reference/protocol.md").fences.filter { $0.language == "ini" }

        XCTAssertGreaterThanOrEqual(fences.count, 4)
        for fence in fences {
            XCTAssertEqual(grammarFaults(fence.text), [], fence.text)
        }
    }

    func testAnErrorNamesItsHelpAndTheCallFailsWithIt() async throws {
        let fence = try XCTUnwrap(RepoDoc("docs/reference/protocol.md").fences.first { $0.language == "ini" && $0.text.hasPrefix("error=") })
        try Data(fence.text.utf8).write(to: folder.appendingPathComponent("error.txt"))
        try script("music", toml: "[actions.play]\ntitle = 'Play'", "cat '\(path("error.txt"))'")
        let sheet = try sheet("music")
        let help = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"

        XCTAssertEqual(FrameRoot(text: fence.text).help, help)
        do {
            _ = try await sheet.call("play")
            XCTFail("The call should fail.")
        } catch {
            guard case SpotError.failed(_, let message, let fix) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(message, "Openspot can't reach Music.")
            XCTAssertEqual(fix?.absoluteString, help)
        }
    }

    func testTheEndOfACallAndTheFramesOfALaterCallCarryTheirMarks() throws {
        let fences = try RepoDoc("docs/reference/protocol.md").fences.filter { $0.language == "ini" }
        let end = try XCTUnwrap(fences.first { $0.text.contains("end=0") })
        let later = try XCTUnwrap(fences.first { $0.text.hasPrefix("call=7") })
        var reader = SheetFrames()
        let ending = reader.read(Data(end.text.utf8)).map { SpotLines($0) }
        let calling = reader.read(Data(later.text.utf8)).map { SpotLines($0) }

        XCTAssertEqual(ending.map(\.end), [nil, "0", nil])
        XCTAssertEqual(ending.map(\.blocks.isEmpty), [false, true, false])
        XCTAssertEqual(calling.map(\.call), ["7", nil])
        XCTAssertEqual(calling.map(\.end), [nil, "7"])
    }

    func testAFailedCommandNamesItsHelp() {
        let answer = CommandAnswer(failure: SpotError.failed(1, "Openspot cannot reach Music.", fix: URL(string: "x-apple.systempreferences:pane")))

        XCTAssertEqual(answer.output, "help=x-apple.systempreferences:pane\n")
    }
}
