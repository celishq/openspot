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

@Sendable func answer(_ request: Data, handed: FileHandle?, tally: Tally, folder: URL) async -> Data {
    let text = String(decoding: request, as: UTF8.self)
    if text.hasPrefix("hand "), let handed {
        Task.detached {
            handed.write(Data(text.dropFirst(5).utf8))
            try? handed.close()
        }
        return Data()
    }
    if text == "die" { exit(3) }
    if text == "empty" { return Data() }
    if text.hasPrefix("echo ") { return Data(text.dropFirst(5).utf8) }
    if text == "slow" {
        try? Data().write(to: folder.appendingPathComponent("slow"))
        try? await Task.sleep(for: .seconds(2))
    }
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
        let place = URL(fileURLWithPath: folder, isDirectory: true)
        let idles = place.appendingPathComponent("idles")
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
        }, handed: { await answer($0, handed: $1, tally: tally, folder: place) })
    }
    do {
        let handed = arguments[1] == "hand" ? FileHandle.standardOutput : nil
        let result = try capability.call(FileHandle.standardInput.readDataToEndOfFile(), handing: handed)
        FileHandle.standardOutput.write(result)
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
        exit(1)
    }
}

run()
