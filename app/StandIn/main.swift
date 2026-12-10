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

@Sendable func answer(_ request: Data, tally: Tally, folder: URL) async -> Data {
    let text = String(decoding: request, as: UTF8.self)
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

nonisolated(unsafe) var socket: CommandSocket?

func run() -> Never {
    let arguments = CommandLine.arguments
    if arguments.count > 4, arguments[1] == "spots" {
        let folder = URL(fileURLWithPath: arguments[4], isDirectory: true)
        let spot = Spot(id: "work", name: "Work", url: URL(fileURLWithPath: arguments[3]), dataName: "work")
        Task { @MainActor in
            guard let sentry = Sentry(program: URL(fileURLWithPath: arguments[2])) else { exit(2) }
            let runs = SpotRuns(cache: SpotCache(folder: folder.appendingPathComponent("cache")), timeline: folder.appendingPathComponent("timeline"))
            let environment = ProcessInfo.processInfo.environment
            let places = AppPlaces(environment: environment, home: folder, defaults: UserDefaults(suiteName: "dev.openspot.standin.\(getpid())") ?? .standard, defaultConfig: nil)
            let api = CommandAPI(mac: Mac(), places: places, runs: runs)
            runs.api = api
            let config = environment["OPENSPOT_CONFIG"] ?? (environment["HOME"] ?? NSHomeDirectory()) + "/.config/openspot"
            socket = CommandSocket(folder: URL(fileURLWithPath: config, isDirectory: true), api: api)
            ProcessGroups.guarded(by: sentry)
            print(sentry.pid)
            fflush(stdout)
            Task { _ = try? await runs.answer(of: spot, "go", input: "go") }
            Thread.detachNewThread {
                _ = readLine()
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { runs.quit() }
                    exit(0)
                }
            }
        }
        dispatchMain()
    }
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
        }) { await answer($0, tally: tally, folder: place) }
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
