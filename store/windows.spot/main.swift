#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `sources/`. The call of `place` or `zone` stays open until the person
// chooses an area or hides the board, and each move of a window goes through `openspot window move`. A move that
// Accessibility refuses opens its settings.
import AppKit

let board = Board()
let moves = Moves()
let zones = Zones()
var shown: String?

/// Moves the front window, keeps the frame it had, then ends the call.
func move(_ window: Held?, to frame: String, call: String) {
    DispatchQueue.global().async {
        let done = openspot(["window", "move", frame])
        let text = String(decoding: done.output + done.errors, as: UTF8.self)
        DispatchQueue.main.async {
            if done.status == 0, let window { moves.keep(window) }
            moved(status: done.status, text: text, call: call)
        }
    }
}

/// Without Accessibility it opens the settings page that the move names, and shows no failure.
func moved(status: Int32, text: String, call: String) {
    board.land()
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

/// Answers `keys` with what each key makes of the block and quits, so a test reaches the board's rules with no window.
/// A key is an arrow, such as `left`, `shift+left` or `option+left`, a cell under the pointer, such as `0,0`, or a drag of cells, such as `0,0-2,5`.
let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "keys" {
    func rect(_ text: String) -> CGRect? {
        let numbers = text.split(separator: " ").compactMap { Double($0) }
        return numbers.count == 4 ? CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3]) : nil
    }
    let rects = arguments.dropFirst().prefix(2).map { $0.split(separator: ";").compactMap { rect(String($0)) } }
    guard rects.count == 2, let window = rects[0].first, !rects[1].isEmpty else {
        FileHandle.standardError.write(Data("Use: windows keys '<x y width height>' '<area>[;<area>]...' <key>...\n".utf8))
        exit(2)
    }
    var desk = Desk(areas: rects[1], window: window)
    for key in arguments.dropFirst(3) {
        let parts = key.split(separator: "+").map(String.init)
        if let way = parts.last.flatMap(Desk.Way.init) {
            desk.press(parts.count == 1 ? .place : parts[0] == "shift" ? .size : .slide, way)
        } else {
            let corners = key.split(separator: "-").map { $0.split(separator: ",").compactMap { Int($0) } }
            desk.point(from: (corners[0][0], corners[0][1]), to: (corners.last![0], corners.last![1]), columns: Board.columns, rows: Board.rows)
        }
        print("\(desk.frame?.words ?? "")|\(desk.block?.words ?? "")")
    }
    exit(0)
}

/// Keeps the block of a zone and gives its action the picture of it. A new zone gets an action with its name, and then
/// Openspot records its shortcut.
func save(_ zone: Zone, call: String) {
    guard let block = zone.block else { return Link.end(call) }
    let id = zone.id ?? zones.id(for: zone.name)
    zones.keep(block, as: id)
    let action = ["action", "add", id, "--icon", zones.icon(of: block)]
    let steps = zone.id == nil ? [action + ["--title", zone.name], ["setting", "change", "key.\(id)"]] : [action]
    DispatchQueue.global().async {
        for words in steps {
            let done = openspot(words)
            guard done.status != 0 else { continue }
            _ = openspot(["notify", String(decoding: done.errors, as: UTF8.self).split(separator: "\n").last.map(String.init) ?? "Openspot cannot save the zone."])
            break
        }
        DispatchQueue.main.async { Link.end(call) }
    }
}

/// The name that the action of a zone has now, which the person can change in Settings.
func name(of id: String) -> String? {
    let list = String(decoding: openspot(["action", "list"]).output, as: UTF8.self)
    let block = list.components(separatedBy: "\n\n").first { $0.hasPrefix("item=\(id)\n") }
    return block?.split(separator: "\n").first { $0.hasPrefix("title=") }.map { Link.plain(String($0.dropFirst(6))) }
}

/// Shows the board, to place the front window or to choose the block of a zone.
func show(_ zone: Zone?, call: String) {
    let front = Front.read()
    board.show(front, before: front.window.flatMap(moves.before), zone: zone) { choice in
        shown = nil
        switch choice {
        case nil: Link.end(call)
        case .place(let frame)?: move(front.window, to: frame.words, call: call)
        case .save(let zone)?:
            board.land()
            save(zone, call: call)
        }
    }
}

Link.listen { call in
    Link.start(call.id)
    let action = call.arguments.first ?? ""
    guard action == "place" || action == "zone" else {
        if let block = zones.block(of: action) { return move(Front.read().window, to: block.parts, call: call.id) }
        return moved(status: 1, text: "This zone has no area. Press its icon in the Settings of Windows.", call: call.id)
    }
    guard shown == nil else { return Link.end(call.id) }
    shown = call.id
    guard action == "zone" else { return show(nil, call: call.id) }
    guard let id = call.input("openspot.item") else { return show(Zone(name: ""), call: call.id) }
    DispatchQueue.global().async {
        let name = name(of: id)
        DispatchQueue.main.async {
            guard shown == call.id else { return }
            show(Zone(id: id, name: name ?? "Zone", block: zones.block(of: id)), call: call.id)
        }
    }
} stop: { id in
    guard id == shown else { return }
    board.hide()
    guard id == shown else { return }
    shown = nil
    Link.end(id)
} end: {
    exit(0)
}
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
