import XCTest
@testable import OpenspotCore

@MainActor
final class AttachmentOverHubTests: AttachmentCase {
    func testEachOpenOfThePanelOverTheHubAsksItsAttachmentSourcesAgain() async throws {
        try taker("keep", takes: "'url'")
        try source(adds: "url=https://example.com/a")
        await openPanel()
        try await wait("the run of the first open") { self.log("tab-log").count == 1 && !self.model.runs.isShowing }
        model.openHub()

        for count in 2...3 {
            XCTAssertTrue(model.raisePanel())
            try await wait("the panel over the Hub") { self.model.isShown }
            try await wait("run \(count) of the source") { self.log("tab-log").count == count && !self.model.runs.isShowing }
            model.panelWillHide()
            XCTAssertTrue(model.isHubOpen)
        }
    }

    func testAnOpenBeforeThePanelHasHiddenAsksNoSourceAgain() async throws {
        try taker("keep", takes: "'url'")
        try source(adds: "url=https://example.com/a")
        await openPanel()
        try await wait("the run of the first open") { self.log("tab-log").count == 1 && !self.model.runs.isShowing }

        model.panelWillHide()
        model.panelWillShow()
        XCTAssertFalse(model.runs.byID["tab"]?.isShowing ?? true)
        model.panelWillHide()
        model.panelDidHide()
        model.panelWillShow()

        try await wait("the run of the next open") { self.log("tab-log").count == 2 && !self.model.runs.isShowing }
    }
}
