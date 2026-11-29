import XCTest
@testable import OpenspotCore

@MainActor
final class ToastIconTests: PanelCase {
    func testAToastWithNoIconTakesTheIconOfItsSpot() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()

        model.toast(ToastNote(words: "Uploaded"), of: "upload")

        XCTAssertEqual(model.toasts.queue.first?.icon, .symbol("tray"))
    }

    func testAToastKeepsItsOwnIcon() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()

        model.toast(try ToastNote(.init(words: "Uploaded", icon: "📦")), of: "upload")

        XCTAssertEqual(model.toasts.queue.first?.icon, .glyph("📦"))
    }

    func testAPictureOfAToastIsAFileOfItsSpot() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()

        model.toast(try ToastNote(.init(words: "Uploaded", icon: "box.png")), of: "upload")

        XCTAssertEqual(model.toasts.queue.first?.icon, .image(spots.spotFile("upload").deletingLastPathComponent().appendingPathComponent("box.png").path))
    }

    func testAFailureShowsItsMarkInPlaceOfTheSpotsIcon() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()

        model.toast(.failure("Upload failed."), of: "upload")

        XCTAssertNil(model.toasts.queue.first?.icon)
    }

    func testAToastOfOpenspotItselfHasNoIcon() {
        model.toast(ToastNote(words: "Copied the link."))

        XCTAssertNil(model.toasts.queue.first?.icon)
    }
}
