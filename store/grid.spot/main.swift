#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `grid/` and its Swift helper. An open of the panel starts it, so it
// warms the grid and serves the later calls of Grid while the panel shows, and a press shows the grid at once. It exits
// once nothing shows Grid and no grid shows. The call of a press stays open until the person picks a block or hides the grid, and the
// pick moves the front window with `openspot window move`. A move that Accessibility refuses opens its settings.
import AppKit

let grid = Grid()
var shown: String?
var isAway = false

/// Moves the front window to the block, then ends the call. Without Accessibility it opens the settings page that the
/// move names, and shows no failure.
func move(to pick: Pick, call: Call) {
    let move = Process()
    let output = Pipe()
    move.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    move.arguments = ["openspot", "window", "move", pick.text]
    var environment = ProcessInfo.processInfo.environment
    environment["OPENSPOT_LINK"] = call.token
    move.environment = environment
    move.standardInput = FileHandle.nullDevice
    move.standardOutput = output
    move.standardError = output
    move.terminationHandler = { done in
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        DispatchQueue.main.async { moved(status: done.terminationStatus, text: text, call: call) }
    }
    do { try move.run() } catch { moved(status: 1, text: "", call: call) }
}

func moved(status: Int32, text: String, call: Call) {
    grid.land()
    let lines = text.split(separator: "\n").map(String.init)
    guard status != 0 else { return done(call) }
    guard let link = lines.first(where: { $0.hasPrefix("help=") }).map({ String($0.dropFirst(5)) }) else {
        return Openspot.run(["notify", lines.last ?? "Openspot cannot move the window."], for: call) { _, _, _ in done(call) }
    }
    run(["open", link]) { done(call) }
}

/// Ends the call of a press, and exits when nothing shows Grid anymore.
func done(_ call: Call) {
    Openspot.end(call)
    if isAway, shown == nil { exit(0) }
}

/// Runs a command, then calls `done` on the main queue.
func run(_ words: [String], done: @escaping () -> Void) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = words
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = FileHandle.nullDevice
    process.terminationHandler = { _ in DispatchQueue.main.async(execute: done) }
    do { try process.run() } catch { done() }
}

/// Answers `pick` and `frames` with the math of the grid and quits, so a test reaches it with no window.
let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "frames" {
    let numbers = arguments.dropFirst().compactMap { Double($0) }
    guard numbers.count == 6, numbers[0] > 0, numbers[1] > 0 else {
        FileHandle.standardError.write(Data("Use: grid frames <columns> <rows> <x> <y> <width> <height>\n".utf8))
        exit(2)
    }
    let columns = Int(numbers[0]), rows = Int(numbers[1])
    let area = CGRect(x: numbers[2], y: numbers[3], width: numbers[4], height: numbers[5])
    var lines: [String] = []
    for first in 0..<columns * rows {
        for last in first..<columns * rows {
            let pick = Pick(columns: columns, rows: rows, from: (first % columns, first / columns), to: (last % columns, last / columns))
            let frame = pick.frame(in: area)
            lines.append("\(pick.text)|\([frame.minX, frame.minY, frame.width, frame.height].map { String(Int($0)) }.joined(separator: " "))")
        }
    }
    print(lines.joined(separator: "\n"))
    exit(0)
}
if arguments.first == "pick" {
    let numbers = arguments.dropFirst().compactMap { Int($0) }
    guard numbers.count == 6, numbers[0] > 0, numbers[1] > 0 else {
        FileHandle.standardError.write(Data("Use: grid pick <columns> <rows> <column> <row> <column> <row>\n".utf8))
        exit(2)
    }
    print(Pick(columns: numbers[0], rows: numbers[1], from: (numbers[2], numbers[3]), to: (numbers[4], numbers[5])).text)
    exit(0)
}

Openspot.calls { call in
    Openspot.start(call)
    switch call.word {
    case "show":
        if call.value("input.openspot.event") == "openspot.panel.open" { grid.warm() }
        Openspot.end(call)
    case "place":
        guard shown == nil else { return Openspot.end(call) }
        shown = call.id
        grid.show { pick in
            shown = nil
            guard let pick else { return done(call) }
            move(to: pick, call: call)
        }
    default: Openspot.end(call)
    }
} stop: { id in
    if id == shown { grid.hide() }
} event: { event in
    guard event.name == "openspot.panel.away" else { return }
    isAway = true
    if shown == nil { exit(0) }
}
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
