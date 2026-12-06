import XCTest
@testable import OpenspotCore

final class FrameFaultTests: XCTestCase {
    private let text = "frame=\nclass=gap-inner glow\n\ntext=song\nvalue=A\nshade=dark\n\nbutton=go\n"

    func testAFaultMarksTheLineOfTheKeyOrValueItNamesInsideItsBlock() {
        let faults = FrameFault.faults([
            "the root has an unknown class: glow",
            "the part song has an unknown key: shade",
            "the button go needs a title",
            "the sheet has no parts",
        ], in: text)

        XCTAssertEqual(faults.map(\.line), [2, 6, 8, nil])
        XCTAssertEqual(faults.map(\.words).last, "the sheet has no parts")
    }

    func testAnIDThatIsAlsoAWordStillFindsItsBlock() {
        let faults = FrameFault.faults(["the part a names the parent b, which no part has"], in: "frame=\n\ntext=b\n\ntext=a\nparent=b\n")

        XCTAssertEqual(faults.map(\.line), [5])
    }
}
