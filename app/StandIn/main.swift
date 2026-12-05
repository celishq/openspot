import Foundation
import OpenspotCore

actor Tally {
    private var count = 0
    private(set) var isHeld = false

    func hold(_ held: Bool) {
        isHeld = held
    }

    func next() -> Int {
        count += 1
        return count
    }
}

@Sendable func answer(_ request: Data, tally: Tally) async -> Data {
    let text = String(decoding: request, as: UTF8.self)
    if text == "die" { exit(3) }
    if text == "empty" { return Data() }
    if text.hasPrefix("echo ") { return Data(text.dropFirst(5).utf8) }
    if text == "slow" { try? await Task.sleep(for: .seconds(2)) }
    if text == "hold" || text == "free" { await tally.hold(text == "hold") }
    return Data("pid=\(getpid())\ncount=\(await tally.next())\n".utf8)
}

func run() -> Never {
    let arguments = CommandLine.arguments
    let environment = ProcessInfo.processInfo.environment
    guard arguments.count == 3, let folder = environment["STANDIN_FOLDER"] else { exit(2) }
    let capability = Capability(
        name: arguments[2],
        folder: URL(fileURLWithPath: folder, isDirectory: true),
        idle: environment["STANDIN_IDLE"].flatMap(TimeInterval.init) ?? 30
    )
    if arguments[1] == "helper" {
        let tally = Tally()
        let idles = URL(fileURLWithPath: folder, isDirectory: true).appendingPathComponent("idles")
        capability.serve(isBusy: {
            let line = Data("idle\n".utf8)
            if let file = try? FileHandle(forWritingTo: idles) {
                file.seekToEndOfFile()
                file.write(line)
                try? file.close()
            } else {
                try? line.write(to: idles)
            }
            return await tally.isHeld
        }) { await answer($0, tally: tally) }
    }
    do {
        let result = try capability.call(FileHandle.standardInput.readDataToEndOfFile())
        FileHandle.standardOutput.write(result)
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
        exit(1)
    }
}

run()
