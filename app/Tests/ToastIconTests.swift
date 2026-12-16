import XCTest
@testable import OpenspotCore

@MainActor
final class ToastIconTests: PanelCase {
    func testAToastShowsItsOwnIconOrItsSpotsOrTheMarkOfItsKind() async throws {
        try script("upload", toml: "icon = 'tray'", "true")
        await model.reload()
        let cases: [(name: String, note: ToastNote, mark: ToastMark)] = [
            ("no icon", ToastNote(words: "Uploaded"), .icon(.symbol("tray"))),
            ("its own icon", try ToastNote(.init(notice: .init(title: "Uploaded", icon: "📦"))), .icon(.glyph("📦"))),
            ("a picture", try ToastNote(.init(notice: .init(title: "Uploaded", icon: "box.png"))), .icon(.image(spots.spotFile("upload").deletingLastPathComponent().appendingPathComponent("box.png").path))),
            ("a failure", .failure("Upload failed."), .symbol("exclamationmark.triangle.fill")),
            ("work", .work("Uploading."), .work)
        ]

        for test in cases {
            model.toast(test.note, of: "upload")
            XCTAssertEqual(model.toasts.queue.first?.mark, test.mark, test.name)
        }
    }

    func testAToastOfOpenspotItselfShowsTheCheck() {
        model.toast(ToastNote(words: "Copied the link."))

        XCTAssertEqual(model.toasts.queue.first?.mark, .symbol("checkmark.circle.fill"))
    }
}
