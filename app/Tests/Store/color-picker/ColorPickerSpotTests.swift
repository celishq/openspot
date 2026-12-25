import XCTest
@testable import OpenspotCore

final class ColorPickerSpotTests: RepoSpotsCase {
    private func pickColor(answer: String, in folder: URL) async throws {
        let script = "#!/bin/sh\n[ \"$1 $2\" = 'color pick' ] && { printf '%s' '\(answer)'; exit 0; }\n\(Self.fakeOpenspot(in: folder))\n"
        try script.writeScript(to: folder.appendingPathComponent("tools/openspot"))
        let picker = try shipped("Color picker")
        return try await picker.perform(ScriptEntry.press.name, timeout: 60)
    }

    func testTheColorPickerCopiesAPickAndNothingOnACancel() async throws {
        try await withPrivateHome { folder in
            try await self.pickColor(answer: "#0080FF", in: folder)
            XCTAssertEqual(self.toasts(in: folder), ["Copied #0080FF"])
            XCTAssertEqual(try self.read("clipboard", in: folder), "#0080FF")
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("direct").path))

            try FileManager.default.removeItem(at: folder.appendingPathComponent("clipboard"))
            try await self.pickColor(answer: "", in: folder)
            XCTAssertEqual(self.toasts(in: folder), ["Copied #0080FF"])
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("clipboard").path))
        }
    }
}
