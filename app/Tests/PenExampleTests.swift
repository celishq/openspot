import XCTest
@testable import OpenspotCore

final class PenExampleTests: RepoSpotsCase {
    private func standIn(_ folder: URL) -> [String: String] {
        ["overlay.swift": """
        import Foundation
        \(Self.note(to: folder))
        final class Overlay {
            private let closed: () -> Void
            init(closed: @escaping () -> Void) { self.closed = closed }
            func show() {
                note("show")
                guard ProcessInfo.processInfo.environment["PEN_ESCAPE"] == "1" else { return }
                DispatchQueue.main.async {
                    self.close()
                    self.closed()
                }
            }
            func close() { note("close") }
        }
        """]
    }

    private func pen(in folder: URL, first: String = "show", escape: Bool = false) async throws -> ServedSpot {
        let program = try await swiftSpot("pen", in: folder, standIns: standIn(folder))
        return try served(program, as: "pen", first: first, home: folder, variables: ["PEN_ESCAPE": escape ? "1" : ""])
    }

    func testAPressHoldsItsCallWhileTheOverlayShowsAndASecondPressClosesItAndEndsBoth() async throws {
        let folder = try temporaryFolder()
        let spot = try await pen(in: folder, first: "draw")
        defer { spot.stop() }

        try await wait("the overlay") { self.notes(in: folder) == "show\n" }
        XCTAssertEqual(spot.frames.ends, [])
        spot.send(text: "call=1\ntoken=t1\narg=draw\n\n")
        try await wait("the end of both presses") { Set(spot.frames.ends) == ["0", "1"] }
        XCTAssertEqual(notes(in: folder), "show\nclose\n")
        spot.send(text: "call=2\ntoken=t2\narg=draw\n\n")
        try await wait("a new overlay") { self.notes(in: folder) == "show\nclose\nshow\n" }

        XCTAssertEqual(Set(spot.frames.ends), ["0", "1"])
    }

    func testAStopOfThePressClosesTheOverlay() async throws {
        let folder = try temporaryFolder()
        let spot = try await pen(in: folder)
        defer { spot.stop() }

        spot.send(text: "call=1\ntoken=t1\narg=draw\n\n")
        try await wait("the overlay") { self.notes(in: folder) == "show\n" }
        spot.send(text: "stop=1\n\n")
        try await wait("the end of the press") { spot.ends == ["1"] }

        XCTAssertEqual(notes(in: folder), "show\nclose\n")
    }

    func testAnOverlayThatThePersonClosesEndsItsCall() async throws {
        let folder = try temporaryFolder()
        let spot = try await pen(in: folder, escape: true)
        defer { spot.stop() }

        spot.send(text: "call=1\ntoken=t1\narg=draw\n\n")
        try await wait("the end of the press") { spot.ends == ["1"] }

        XCTAssertEqual(notes(in: folder), "show\nclose\n")
    }

    func testAwayEndsTheSpotOnceTheOverlayCloses() async throws {
        let folder = try temporaryFolder()
        let spot = try await pen(in: folder)
        defer { spot.stop() }

        spot.send(text: "call=1\ntoken=t1\narg=draw\n\nevent=openspot.panel.away\n\n")
        try await wait("the overlay") { self.notes(in: folder) == "show\n" }
        XCTAssertFalse(spot.ended)
        spot.send(text: "stop=1\n\n")

        try await wait("the end of the spot") { !spot.process.isRunning && spot.ended }
    }

    func testTheEndOfTheCallsEndsTheSpotWhileTheOverlayShows() async throws {
        let folder = try temporaryFolder()
        let spot = try await pen(in: folder)
        defer { spot.stop() }

        spot.send(text: "call=1\ntoken=t1\narg=draw\n\n")
        try await wait("the overlay") { self.notes(in: folder) == "show\n" }
        spot.end()

        try await wait("the end of the spot") { !spot.process.isRunning && spot.ended }
    }
}
