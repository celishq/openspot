import Foundation

struct SpotFence: Sendable {
    let sandbox: Sandbox
    private let data: String?
    private let temp: String
    private let home: String

    init(_ sandbox: Sandbox, of spot: Spot, in environment: [String: String]) {
        self.sandbox = sandbox
        data = spot.dataName.map { ScriptProcess.dataFolder(base: environment, dataName: $0).standardizedFileURL.path }
        temp = spot.dataName.map { ScriptProcess.tempFolder(base: environment, dataName: $0).path } ?? environment["TMPDIR"] ?? NSTemporaryDirectory()
        home = environment["HOME"] ?? NSHomeDirectory()
    }

    func allows(reading file: URL) -> Bool {
        sandbox.allows(reading: file, data: data, temp: temp, home: home)
    }

    func allows(writing file: URL) -> Bool {
        sandbox.allows(writing: file, data: data, temp: temp, home: home)
    }
}
