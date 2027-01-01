import XCTest
@testable import OpenspotCore

@MainActor
final class StoreIntentTests: XCTestCase {
    private let asks = [
        ("keep my mac awake", "caffeinate"),
        ("pick a color from the screen", "color-picker"),
        ("hex code of a pixel", "color-picker"),
        ("read news feeds", "rss"),
        ("how much space is left on my disk", "system"),
        ("battery of my airpods", "system"),
        ("battery charge", "system"),
        ("clean up old caches", "junk"),
        ("remind me about this link later", "reminders"),
        ("move a window to half of the screen", "windows"),
        ("annotate my screen", "pen"),
        ("speech to text", "dictate"),
        ("convert currency", "calculator"),
        ("run a shortcut", "shortcuts"),
        ("celebrate", "confetti"),
        ("sketch a diagram", "draw"),
        ("my meetings today", "agenda"),
        ("git branches of my projects", "repos"),
        ("keep files to drag out later", "shelf"),
        ("which spot costs the most", "usage"),
        ("cpu load", "system"),
        ("free memory", "system"),
        ("kill a process", "processes"),
        ("force quit a frozen app", "processes"),
        ("task manager", "processes"),
        ("my mac is slow", "processes"),
        ("why is my fan so loud", "processes"),
        ("what drains my battery", "processes"),
        ("what is running on localhost", "ports"),
        ("address already in use", "ports"),
        ("free a port", "ports"),
        ("translate text to spanish", "translate"),
        ("snap a window to the left half", "windows"),
        ("things i want to buy", "wishes")
    ]

    func testEachAskFindsItsSpotInTheFirstThree() async throws {
        let root = try temporaryFolder()
        let repo = StoreSource(url: Repo.root.appendingPathComponent("store"))
        let places = AppPlaces.test(["OPENSPOT_SPOTS": root.appendingPathComponent("spots").path, "OPENSPOT_CORE": root.appendingPathComponent("core").path])
        let store = Store(places: places)
        _ = await store.show(source: repo.url.path)
        store.choose(.source(repo))

        let missed = asks.filter { ask, id in
            store.search(ask)
            return !store.cards.prefix(3).contains { $0.id == id }
        }.map { "\($0.0) → \($0.1)" }

        XCTAssertEqual(missed, [])
    }
}
