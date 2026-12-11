#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `grid/`, and keeps one process while the panel shows, so a press
// shows the grid at once. The call of a press stays open until the person picks a block or hides the grid, and the
// pick moves the front window with `openspot window move`. A move that Accessibility refuses opens its settings.
import AppKit

let grid = Grid()
var shown: String?

/// Moves the front window to the block, then ends the call. Without Accessibility it opens the settings page that the
/// move names, and shows no failure.
func move(to pick: Pick, call: String) {
    let words = ["window", "move", pick.text]
    DispatchQueue.global().async {
        let done = openspot(words)
        let text = String(decoding: done.output + done.errors, as: UTF8.self)
        DispatchQueue.main.async { moved(status: done.status, text: text, call: call) }
    }
}

func moved(status: Int32, text: String, call: String) {
    grid.land()
    let lines = text.split(separator: "\n").map(String.init)
    guard status != 0 else { return Link.end(call) }
    guard let link = lines.first(where: { $0.hasPrefix("link=") }).map({ String($0.dropFirst(5)) }) else {
        let words = ["notify", lines.last ?? "Openspot cannot move the window."]
        return DispatchQueue.global().async {
            _ = openspot(words)
            DispatchQueue.main.async { Link.end(call) }
        }
    }
    run(["open", link]) { Link.end(call) }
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

/// Runs `openspot` with these words in this program's process group, hands it the bytes on its stdin, and gives back its
/// status, what it printed and its errors.
func openspot(_ words: [String], input: Data = Data()) -> (status: Int32, output: Data, errors: Data) {
    var ends: [[Int32]] = [[0, 0], [0, 0], [0, 0]]
    guard ends.indices.allSatisfy({ pipe(&ends[$0]) == 0 }) else { return (1, Data(), Data()) }
    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    for (fd, end) in [ends[0][0], ends[1][1], ends[2][1]].enumerated() { posix_spawn_file_actions_adddup2(&actions, end, Int32(fd)) }
    for end in ends.joined() { posix_spawn_file_actions_addclose(&actions, end) }
    let arguments = (["openspot"] + words).map { strdup($0) } + [nil]
    var process: pid_t = 0
    let spawned = posix_spawnp(&process, "openspot", &actions, nil, arguments, environ)
    posix_spawn_file_actions_destroy(&actions)
    arguments.forEach { free($0) }
    [ends[0][0], ends[1][1], ends[2][1]].forEach { close($0) }
    let given = FileHandle(fileDescriptor: ends[0][1], closeOnDealloc: true)
    let printed = FileHandle(fileDescriptor: ends[1][0], closeOnDealloc: true)
    let failed = FileHandle(fileDescriptor: ends[2][0], closeOnDealloc: true)
    guard spawned == 0 else { return (127, Data(), Data("Openspot cannot run `openspot`.\n".utf8)) }
    var errors = Data()
    let reading = DispatchGroup()
    DispatchQueue.global().async(group: reading) { errors = failed.readDataToEndOfFile() }
    try? given.write(contentsOf: input)
    try? given.close()
    let output = printed.readDataToEndOfFile()
    reading.wait()
    var status: Int32 = 0
    waitpid(process, &status, 0)
    return (status & 0x7f == 0 ? (status >> 8) & 0xff : 128 + status & 0x7f, output, errors)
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

Link.listen { call in
    Link.start(call.id)
    switch call.arguments.first {
    case "show":
        if call.input("openspot.event") == "openspot.panel.open" { grid.warm() }
        Link.end(call.id)
    case "place":
        guard shown == nil else { return Link.end(call.id) }
        shown = call.id
        grid.show { pick in
            shown = nil
            guard let pick else { return Link.end(call.id) }
            move(to: pick, call: call.id)
        }
    default: Link.end(call.id)
    }
} stop: { id in
    if id == shown { grid.hide() }
} end: {
    exit(0)
}
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
