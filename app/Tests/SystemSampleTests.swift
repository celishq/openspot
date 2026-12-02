import XCTest
@testable import OpenspotCore

final class SystemSampleTests: XCTestCase {
    private let tools = [
        ("pmset", [" -InternalBattery-0 (id=1)\t84%; discharging; 3:12 remaining present: true"]),
        ("system_profiler", ["Bluetooth:", "      Connected:", "          AirPods Pro:", "              Left Battery Level: 72%", "              Right Battery Level: 75%", "              Case Battery Level: 40%", "      Not Connected:"]),
        ("df", ["Filesystem 1024-blocks Used Available", "/dev/disk3s5 1032000000 600000000 432013312"]),
        ("sysctl", ["total = 2048.00M  used = 512.00M  free = 1536.00M  (encrypted)"])
    ]

    func testTheSampleIsWhatSystemPrintsForABusyDay() async throws {
        let folder = try temporaryFolder()
        let bin = folder.appendingPathComponent("tools")
        for (name, lines) in tools {
            try "#!/bin/sh\ncat <<'OUT'\n\(lines.joined(separator: "\n"))\nOUT\n".writeScript(to: bin.appendingPathComponent(name))
        }
        try "#!/bin/sh\ncase \"$*\" in\n  *pcpu*) printf '%s\\n' '38.2 Xcode' '12.5 Safari' '4.1 Music' ;;\n  *rss*) printf '%s\\n' '2457600 Xcode' '1228800 Safari' '409600 Mail' ;;\nesac\n".writeScript(to: bin.appendingPathComponent("ps"))
        let store = Repo.root.appendingPathComponent("store/system.spot")
        let environment = TestEnvironment.values.merging([
            "PATH": bin.path + ":/usr/bin:/bin", "OPENSPOT_SH": Repo.root.appendingPathComponent("app/Shell/openspot.sh").path, "OPENSPOT_DATA": folder.appendingPathComponent("data").path
        ]) { _, new in new }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("data"), withIntermediateDirectories: true)
        var printed = ""

        for try await text in ScriptProcess(url: store.appendingPathComponent("system.sh"), arguments: ["system.load"], mode: .once(input: "input.value=cpu=23 memory=61\n"), limit: 60, base: environment).start() { printed += text }

        let kept = try String(contentsOf: store.appendingPathComponent("samples/1-a-busy-day.frame"), encoding: .utf8)
        XCTAssertEqual(kept, printed, "Save what system.sh prints for this day into store/system.spot/samples/1-a-busy-day.frame.")
    }
}
