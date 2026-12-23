import XCTest
@testable import OpenspotCore

@MainActor
final class PanelCloseTests: PanelCase {
    func testAPressClosesThePanelAtItsAnswerWhenAScriptTakesItAtThePressWhenNoneDoesAndNeverWhenItStays() throws {
        let script = Spot(id: "coffee", name: "Coffee", url: folder)
        let hosted = Spot(id: "broken", name: "Broken", url: folder, host: .fault(FaultSpot(file: folder, name: "Broken", faults: [])))

        XCTAssertTrue(script.takesHandlers)
        XCTAssertFalse(hosted.takesHandlers)
        XCTAssertEqual(PanelClose(.close, of: script), .atAnswer)
        XCTAssertEqual(PanelClose(.close, of: hosted), .atPress)
        XCTAssertEqual(PanelClose(.close, of: nil), .atPress)
        XCTAssertEqual(PanelClose(.stay, of: script), .never)
        XCTAssertEqual(PanelClose(.stay, of: hosted), .never)
    }
}
