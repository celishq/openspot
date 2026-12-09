import XCTest
@testable import OpenspotCore

final class ConfettiSpotTests: RepoSpotsCase {
    private var spotFolder: URL {
        Repo.spot("confetti")
    }

    private var confetti: Spot {
        get throws {
            try XCTUnwrap(try scan.spots.first { $0.id == "confetti" })
        }
    }

    private func program(in folder: URL) async throws -> URL {
        try await swiftSpot("confetti", in: folder)
    }

    private func served(_ program: URL, first: String, input: String? = nil, data: URL) throws -> ServedSpot {
        try ServedSpot(program: program, name: spotFolder.appendingPathComponent("confetti").path, first: first, input: input, home: data, variables: ["OPENSPOT_DATA": data.path])
    }

    func testTheLookRowAsksForEachLookWithTheKeptOneChosenAndTheSampleShowsTheSameForm() async throws {
        let folder = try temporaryFolder()
        let script = try served(try await program(in: folder), first: "look", input: "setting.look=Gold\n", data: folder)
        defer { script.stop() }

        try await wait("the end of the call") { script.frames.ends == ["0"] }
        let frames = script.all
        let sample = try String(contentsOf: spotFolder.appendingPathComponent("samples/1-pick-a-look.frame"), encoding: .utf8)

        let form = try XCTUnwrap(frames.compactMap { ItemForm(output: Frame(text: $0)) }.first)
        let choice = try XCTUnwrap(form.soleChoice)
        XCTAssertEqual(choice.value, "gold")
        XCTAssertEqual(choice.options.map(\.id), ["colorful", "gold", "metallic"])
        let sampled = try XCTUnwrap(ItemForm(output: Frame(text: sample))?.soleChoice)
        XCTAssertEqual(sampled.options, choice.options)
    }

    func testAPickedLookIsKeptByItsTitleInTheSettingAndALookThatCannotPlaySaysWhyWithNoWindow() async throws {
        let folder = try temporaryFolder()
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("looks"), withIntermediateDirectories: true)
        try "title=Broken\ncolor=nope\n".write(to: folder.appendingPathComponent("looks/broken.look"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\necho \"$*\" >> '\(folder.path)/calls'\n".writeScript(to: folder.appendingPathComponent("tools/openspot"))
        let script = try served(try await program(in: folder), first: "look", input: "input.look=broken\n", data: folder)
        defer { script.stop() }

        try await wait("the end of the call") { script.frames.ends == ["0"] }

        XCTAssertEqual(try read("calls", in: folder), "setting set look Broken\nnotify Broken cannot play. Line 2: `nope` is not a colour. Write it as `#RRGGBB`, such as `#FF4D6D`.\n")
    }

    func testAPlayOfTheKeptLookThatCannotPlayEndsItsCallAndAwayEndsTheSpot() async throws {
        let folder = try temporaryFolder()
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("looks"), withIntermediateDirectories: true)
        try "title=Broken\nshape=moon\n".write(to: folder.appendingPathComponent("looks/broken.look"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\necho \"$*\" >> '\(folder.path)/calls'\n".writeScript(to: folder.appendingPathComponent("tools/openspot"))
        let script = try served(try await program(in: folder), first: "show", data: folder)
        defer { script.stop() }

        script.send(text: "call=2\ntoken=t2\narg=play\nsetting.look=Broken\n\n")
        try await wait("the end of the play") { script.ends == ["2"] }
        script.send(text: "event=openspot.panel.away\n\n")

        XCTAssertTrue(try read("calls", in: folder).hasPrefix("notify Broken cannot play. Line 2: there is no shape `moon`."))
        try await wait("the end of the spot") { !script.process.isRunning && script.ended }
    }
}
