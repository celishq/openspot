#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `sources/`. The call of `place` or `zone` stays open until the person
// chooses an area or hides the board, and each move of a window goes through `openspot window move`. A move that
// Accessibility refuses opens its settings.
import AppKit

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "keys" { KeyTrial.run(arguments) }

let board = Board()
let lastPlaces = LastPlaces()
var shown: String?

/// Runs the moves one after another, so a fast second press waits for the first.
let moves = DispatchQueue(label: "moves")
/// The area that each window is on its way to.
var underway: [String: Area] = [:]

/// Moves the front window, keeps the frame it had and the one it got, then ends the call.
func move(_ window: Held?, to frame: String, in area: Area? = nil, call: String) {
    if let window { underway[window.id] = area }
    moves.async {
        let before = now(window)
        let done = openspot(["window", "move", frame])
        let landed = now(window)
        let text = String(decoding: done.output + done.errors, as: UTF8.self)
        DispatchQueue.main.async {
            if let window, underway[window.id] == area { underway[window.id] = nil }
            if done.status == 0, let before, let landed { lastPlaces.keep(before, landed: landed.frame, in: area) }
            moved(status: done.status, text: text, call: call)
        }
    }
}

/// The window with the frame it has now, or as it was read when another window is in front.
func now(_ window: Held?) -> Held? {
    guard let front = Front.read().window, front.id == window?.id else { return window }
    return front
}

/// Takes the front window to the zone of the press, or to the next one when zones share its shortcut.
func press(_ turns: Turns, call: String) {
    let front = Front.read()
    let last = front.window.flatMap { underway[$0.id] ?? lastPlaces.area(of: $0) }
    guard let area = turns.next(after: last, window: front.window?.frame, on: front.displays) else {
        return moved(status: 1, text: "This zone has no area. Press its icon in the Settings of Windows.", call: call)
    }
    move(front.window, to: area.parts, in: area, call: call)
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

/// Keeps a zone, and says why when Openspot cannot.
func save(_ zone: Zone, call: String) {
    DispatchQueue.global().async {
        if let fault = SavedZones.keep(zone) { _ = openspot(["notify", fault]) }
        DispatchQueue.main.async { Link.end(call) }
    }
}

/// Shows the board, and does what the person chooses on it.
func show(_ front: Front, for purpose: Purpose, call: String) {
    board.show(front, for: purpose) { choice in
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
    guard action != "show" else { return Link.end(call.id) }
    guard action == "place" || action == "zone" else {
        return press(Turns(call.inputs("openspot.value").compactMap(Area.init(parts:))), call: call.id)
    }
    guard shown == nil else { return Link.end(call.id) }
    shown = call.id
    guard action == "zone" else {
        let front = Front.read()
        return show(front, for: .place(before: front.window.flatMap(lastPlaces.before)), call: call.id)
    }
    guard let id = call.input("openspot.item") else { return show(Front.read(), for: .choose(Zone(name: "")), call: call.id) }
    DispatchQueue.global().async {
        let zone = SavedZones.read().first { $0.id == id } ?? Zone(id: id, name: "Zone")
        DispatchQueue.main.async {
            guard shown == call.id else { return }
            show(Front.read(), for: .choose(zone), call: call.id)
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
