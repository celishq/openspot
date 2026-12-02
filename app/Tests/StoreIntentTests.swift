import XCTest
@testable import OpenspotCore

@MainActor
final class StoreIntentTests: XCTestCase {
    private let asks = [
        ("keep my mac awake", "caffeinate"),
        ("pick a color from the screen", "color-picker"),
        ("hex code of a pixel", "color-picker"),
        ("read news feeds", "rss"),
        ("how much space is left on my disk", "disk"),
        ("battery of my airpods", "devices"),
        ("battery charge", "battery"),
        ("clean up old caches", "junk"),
        ("remind me about this link later", "snooze"),
        ("move a window to half of the screen", "grid"),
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
        ("cpu load", "cpu"),
        ("free memory", "memory"),
        ("hand the open browser tab to a spot", "browser-tab"),
        ("things i want to buy", "wishes")
    ]

    func testEachAskFindsItsSpotInTheFirstThree() async throws {
        let root = try temporaryFolder()
        let builtIn = Repo.root.appendingPathComponent("store")
        let places = AppPlaces(
            environment: [
                "OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path,
                "OPENSPOT_CORE": root.appendingPathComponent("core").path, "OPENSPOT_STORE": builtIn.path
            ],
            home: root,
            defaults: UserDefaults(suiteName: "openspot-intent-\(UUID().uuidString)") ?? .standard,
            defaultConfig: nil
        )
        let store = Store(places: places)
        await store.read()
        store.choose(.source(.builtIn(builtIn)))

        let missed = asks.filter { ask, id in
            store.search(ask)
            return !store.cards.prefix(3).contains { $0.id == id }
        }.map { "\($0.0) → \($0.1)" }

        XCTAssertEqual(missed, [])
    }
}
