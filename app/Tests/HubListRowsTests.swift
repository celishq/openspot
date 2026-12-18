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

    private func outline(_ rows: [String]) -> HubListRows {
        HubListRows(count: { rows.count }, index: { [height] point in
            let index = Int(point.y / height)
            return rows.indices.contains(index) ? index : nil
        }, frame: { [height] index in
            CGRect(x: 0, y: CGFloat(index) * height, width: 200, height: height)
        })
    }

    private func outlineRows(of hub: HubBook) -> [String] {
        hub.groups.flatMap { group in
            ["head:\(group.id)"] + (group.isFolded ? [] : (group.state == nil ? [] : ["state"]) + group.items.map(\.id) + (group.showAll == nil ? [] : ["all"]))
        } + (hub.elsewhere == nil ? [] : ["elsewhere"])
    }

    func testARowAtAPointIsTheItemTheOutlineShowsThere() async throws {
        try await arrange()
        let rows = outlineRows(of: model.hub)
        model.hub.keep(listRows: outline(rows))
        let beta = try XCTUnwrap(rows.firstIndex(of: "beta"))

        XCTAssertEqual(model.hubRow(atWindow: CGPoint(x: 5, y: CGFloat(beta) * height + 5)), "beta")
        XCTAssertNil(model.hubRow(atWindow: CGPoint(x: 5, y: 5)))
        XCTAssertEqual(model.hub.frame(inWindowOf: "beta"), CGRect(x: 0, y: CGFloat(beta) * height, width: 200, height: height))
    }

    func testAFoldedGroupKeepsItsHeadAndDropsItsRows() async throws {
        try await arrange()
        let group = try XCTUnwrap(model.hub.groups.first { !$0.title.isEmpty && $0.items.contains { $0.id == "beta" } })
        model.fold(group.id)
        let rows = outlineRows(of: model.hub)
        model.hub.keep(listRows: outline(rows))

        XCTAssertNil(model.hub.frame(inWindowOf: "beta"))
        XCTAssertEqual(model.hub.listIDs.count, rows.count)
    }

    func testAnOutlineOfAnotherCountFindsNoRow() async throws {
        try await arrange()
        model.hub.keep(listRows: outline(outlineRows(of: model.hub) + ["stale"]))

        XCTAssertNil(model.hub.frame(inWindowOf: "beta"))
        XCTAssertNil(model.hubRow(atWindow: CGPoint(x: 5, y: 25)))
    }
}
