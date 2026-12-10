import ImageIO
import XCTest
@testable import OpenspotCore

final class TinyShotExampleTests: RepoSpotsCase {
    private func fakeScreen(in folder: URL) throws {
        let path = folder.path
        try """
        #!/bin/sh
        echo "$*" >> '\(path)/calls'
        case "$1 $2" in
          'screen shot') cat '\(path)/shot.png' 2>/dev/null || true ;;
          'clipboard copy') cat > '\(path)/clipboard' ;;
          'notify '*) shift; printf '%s\\n' "$*" >> '\(path)/toasts' ;;
        esac

        """.writeScript(to: folder.appendingPathComponent("tools/openspot"))
    }

    private func png(width: Int, height: Int, to file: URL) throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 0.2, green: 0.4, blue: 0.9, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    func testTinyShotCopiesTheAreaAsAJPEGOfHalfItsWidth() async throws {
        let spot = try spot(named: "Tiny Shot")
        try await withPrivateHome { folder in
            try self.fakeScreen(in: folder)
            try self.png(width: 400, height: 200, to: folder.appendingPathComponent("shot.png"))

            try await spot.perform("shoot", timeout: 60)

            let copied = try Data(contentsOf: folder.appendingPathComponent("clipboard"))
            let source = try XCTUnwrap(CGImageSourceCreateWithData(copied as CFData, nil))
            XCTAssertEqual(CGImageSourceGetType(source) as String?, "public.jpeg")
            XCTAssertEqual(CGImageSourceCreateImageAtIndex(source, 0, nil)?.width, 200)
            XCTAssertEqual(Set(try self.read("calls", in: folder).split(separator: "\n")), ["screen shot area -", "clipboard copy", "notify Copied a smaller picture."])
            XCTAssertEqual(self.toasts(in: folder), ["Copied a smaller picture."])
        }
    }

    func testTinyShotThatThePersonCancelsCopiesNothingAndSaysNothing() async throws {
        let spot = try spot(named: "Tiny Shot")
        try await withPrivateHome { folder in
            try self.fakeScreen(in: folder)

            try await spot.perform("shoot", timeout: 60)

            XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("clipboard")), Data())
            XCTAssertEqual(self.toasts(in: folder), [])
        }
    }
}
