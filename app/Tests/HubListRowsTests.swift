import XCTest
@testable import OpenspotCore

@MainActor
final class HubListRowsTests: PanelCase {
    private let height: CGFloat = 20

    private func arrange() async throws {
        for name in ["alpha", "beta", "gamma"] {
            try script(name, toml: "title = '\(name.capitalized)'", "")
        }
        await model.reload()
        model.arrange()
        model.show(layout: .list)
    }

    private func outline(_ rows: [String?]) -> HubListRows {
        HubListRows(count: { rows.count }, index: { [height] point in
            let index = Int(point.y / height)
            return rows.indices.contains(index) ? index : nil
        }, frame: { [height] index in
            CGRect(x: 0, y: CGFloat(index) * height, width: 200, height: height)
        })
    }

    func testARowAtAPointIsTheItemTheOutlineShowsThere() async throws {
        try await arrange()
        let rows = model.hub.outline.ids
        model.hub.keep(listRows: outline(rows))
        let beta = try XCTUnwrap(rows.firstIndex(of: "beta"))

        XCTAssertEqual(model.hubRow(atWindow: CGPoint(x: 5, y: CGFloat(beta) * height + 5)), "beta")
        XCTAssertNil(model.hubRow(atWindow: CGPoint(x: 5, y: 5)))
        XCTAssertEqual(model.hub.frame(inWindowOf: "beta"), CGRect(x: 0, y: CGFloat(beta) * height, width: 200, height: height))
    }
}
