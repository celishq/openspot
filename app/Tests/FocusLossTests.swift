import XCTest
@testable import OpenspotCore

final class FocusLossTests: XCTestCase {
    func testEachStepOfALossClosesWaitsOrFollowsTheDrag() {
        let loss = FocusLoss(dragCount: 4)
        let cases: [(name: String, isPressed: Bool, dragCount: Int, holdsFiles: Bool, step: FocusLoss.Step)] = [
            ("a loss with no press closes at once", false, 4, false, .close),
            ("a press with no drag waits", true, 4, false, .wait),
            ("a press that ends with no drag closes", false, 4, true, .close),
            ("a drag of files that the press starts keeps the panel", true, 5, true, .followDrag),
            ("the files of an earlier drag do not keep the panel", true, 4, true, .wait),
            ("a drag of no files waits", true, 5, false, .wait),
            ("a drag of no files closes as the press ends", false, 5, false, .close),
            ("a drag that ended before it was seen closes", false, 5, true, .close)
        ]

        for step in cases {
            XCTAssertEqual(loss.step(isPressed: step.isPressed, dragCount: step.dragCount, holdsFiles: step.holdsFiles), step.step, step.name)
        }
    }
}
