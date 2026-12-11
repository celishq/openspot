import XCTest
@testable import OpenspotCore

final class TinyShotExampleTests: RepoSpotsCase {
    private func fakeScreen(in folder: URL, optimize: URL) throws {
        let path = folder.path
        try """
        #!/bin/sh
        echo "$*" >> '\(path)/calls'
        case "$1 $2" in
          'screen shot') cat '\(path)/shot.png' 2>/dev/null || true ;;
          'run optimizer.optimize') cat > '\(path)/given'; '\(optimize.path)' optimize < /dev/null || exit $?; cat '\(path)/sent' 2>/dev/null || true ;;
          'pipe in') cat '\(path)/given' ;;
          'pipe out') cat > '\(path)/sent' ;;
          'clipboard copy') cat > '\(path)/clipboard' ;;
          'notify '*) shift; printf '%s\\n' "$*" >> '\(path)/toasts' ;;
        esac

        """.writeScript(to: folder.appendingPathComponent("tools/openspot"))
    }

    func testTinyShotCopiesTheAreaThroughOptimizeAsASmallerPicture() async throws {
        let spot = try spot(named: "Tiny Shot")
        try await withPrivateHome { folder in
            try self.fakeScreen(in: folder, optimize: try await self.swiftSpot("optimize", in: folder))
            let shot = try TestPicture.png(width: 400, height: 200)
            try shot.write(to: folder.appendingPathComponent("shot.png"))

            try await spot.perform("shoot", timeout: 60)

            let copied = try Data(contentsOf: folder.appendingPathComponent("clipboard"))
            XCTAssertEqual(TestPicture.read(copied).type, "public.jpeg")
            XCTAssertLessThan(copied.count, shot.count)
            XCTAssertEqual(try self.read("calls", in: folder).split(separator: "\n").sorted(), ["clipboard copy", "pipe in", "pipe out", "run optimizer.optimize", "screen shot area -"])
            XCTAssertEqual(self.toasts(in: folder), [])
        }
    }

    func testTinyShotThatThePersonCancelsCopiesNothingAndSaysNothing() async throws {
        let spot = try spot(named: "Tiny Shot")
        try await withPrivateHome { folder in
            try self.fakeScreen(in: folder, optimize: try await self.swiftSpot("optimize", in: folder))

            try await spot.perform("shoot", timeout: 60)

            XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("clipboard")), Data())
            XCTAssertEqual(self.toasts(in: folder), [])
        }
    }
}
