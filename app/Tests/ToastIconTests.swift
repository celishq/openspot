import XCTest
@testable import OpenspotCore

@MainActor
final class ToastIconTests: PanelCase {
    func testAToastWithNoIconTakesTheIconOfItsSpot() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()

        model.toast(ToastNote(words: "Uploaded"), of: "upload")

        XCTAssertEqual(model.toasts.queue.first?.mark, .icon(.symbol("tray")))
    }

    func testAToastKeepsItsOwnIcon() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()

        model.toast(try ToastNote(.init(words: "Uploaded", icon: "📦")), of: "upload")

        XCTAssertEqual(model.toasts.queue.first?.mark, .icon(.glyph("📦")))
    }

    func testAPictureOfAToastIsAFileOfItsSpot() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()

        model.toast(try ToastNote(.init(words: "Uploaded", icon: "box.png")), of: "upload")

        XCTAssertEqual(model.toasts.queue.first?.mark, .icon(.image(spots.spotFile("upload").deletingLastPathComponent().appendingPathComponent("box.png").path)))
    }

    func testAFailureShowsTheWarningInPlaceOfTheSpotsIcon() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()

        model.toast(.failure("Upload failed."), of: "upload")

        XCTAssertEqual(model.toasts.queue.first?.mark, .symbol("exclamationmark.triangle.fill"))
    }

    func testWorkShowsItsSpinnerInPlaceOfTheSpotsIcon() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()

        model.toast(.work("Uploading."), of: "upload")

        XCTAssertEqual(model.toasts.queue.first?.mark, .work)
    }

    func testAToastOfOpenspotItselfShowsTheCheck() {
        model.toast(ToastNote(words: "Copied the link."))

        XCTAssertEqual(model.toasts.queue.first?.mark, .symbol("checkmark.circle.fill"))
    }
}
