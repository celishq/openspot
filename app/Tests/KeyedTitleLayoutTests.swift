import AppKit
import SwiftUI
import XCTest

@MainActor
final class KeyedTitleLayoutTests: XCTestCase {
    private final class Mark: NSView {}

    private struct Block: NSViewRepresentable {
        let name: String

        func makeNSView(context: Context) -> Mark {
            let mark = Mark()
            mark.identifier = NSUserInterfaceItemIdentifier(name)
            return mark
        }

        func updateNSView(_ view: Mark, context: Context) {}
    }

    private func marks(in view: NSView) -> [NSView] {
        view.subviews.flatMap { $0 is Mark ? [$0] : marks(in: $0) }
    }

    private func frames(title: CGFloat, key: CGFloat) throws -> (title: CGRect, key: CGRect) {
        let host = NSHostingView(rootView: KeyedTitleLayout(inset: 6, gap: 4) {
            Block(name: "title").frame(minWidth: 0, idealWidth: title, maxWidth: title).frame(height: 16)
            Block(name: "key").frame(width: key, height: 16)
        }.frame(width: 128, height: 32))
        host.frame = NSRect(x: 0, y: 0, width: 128, height: 32)
        host.layoutSubtreeIfNeeded()
        let found = Dictionary(uniqueKeysWithValues: marks(in: host).map { ($0.identifier?.rawValue ?? "", $0.convert($0.bounds, to: host)) })
        return (try XCTUnwrap(found["title"]), try XCTUnwrap(found["key"]))
    }

    func testAShortTitleStaysInTheMiddle() throws {
        let frames = try frames(title: 40, key: 24)

        XCTAssertEqual(frames.title.midX, 64, accuracy: 0.5)
        XCTAssertEqual(frames.key.maxX, 122, accuracy: 0.5)
    }

    func testATitleThatWouldMeetItsKeyMovesOnlyAsFarAsItMust() throws {
        let frames = try frames(title: 48, key: 36)

        XCTAssertEqual(frames.title.width, 48, accuracy: 0.5)
        XCTAssertEqual(frames.key.minX - frames.title.maxX, 4, accuracy: 0.5)
    }

    func testATitleLongerThanItsRoomIsCutBeforeItsKey() throws {
        let frames = try frames(title: 200, key: 36)

        XCTAssertEqual(frames.title.minX, 6, accuracy: 0.5)
        XCTAssertEqual(frames.key.minX - frames.title.maxX, 4, accuracy: 0.5)
    }
}
