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

/// Moves the front window, keeps the frame it had, then ends the call.
func move(_ window: Held?, to frame: String, call: String) {
    DispatchQueue.global().async {
        let done = openspot(["window", "move", frame])
        let text = String(decoding: done.output + done.errors, as: UTF8.self)
        DispatchQueue.main.async {
            if done.status == 0, let window { lastPlaces.keep(window) }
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

/// Keeps the area of a zone as the value of its action, with the picture of it. A new zone gets an action with its name,
/// and then Openspot records its shortcut.
func save(_ zone: Zone, call: String) {
    guard let area = zone.area else { return Link.end(call) }
    DispatchQueue.global().async {
        let id = zone.id(among: zone.id == nil ? zones() : [])
        let action = ["action", "add", id, "--value", area.parts, "--icon", area.icon()]
        let steps = zone.id == nil ? [action + ["--title", zone.name], ["setting", "change", "key.\(id)"]] : [action]
        for words in steps {
            let done = openspot(words)
            guard done.status != 0 else { continue }
            _ = openspot(["notify", String(decoding: done.errors, as: UTF8.self).split(separator: "\n").last.map(String.init) ?? "Openspot cannot save the zone."])
            break
        }
        DispatchQueue.main.async { Link.end(call) }
    }
}

/// The zones that the spot has now, with the names that the person gave them in Settings.
func zones() -> [Zone] {
    Zone.all(in: String(decoding: openspot(["action", "list"]).output, as: UTF8.self))
}

/// Shows the board, to place the front window or to choose the area of a zone.
func show(_ zone: Zone?, call: String) {
    let front = Front.read()
    board.show(front, before: front.window.flatMap(lastPlaces.before), zone: zone) { choice in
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
        if let area = call.input("openspot.value").flatMap(Area.init(parts:)) { return move(Front.read().window, to: area.parts, call: call.id) }
        return moved(status: 1, text: "This zone has no area. Press its icon in the Settings of Windows.", call: call.id)
    }
    guard shown == nil else { return Link.end(call.id) }
    shown = call.id
    guard action == "zone" else { return show(nil, call: call.id) }
    guard let id = call.input("openspot.item") else { return show(Zone(name: ""), call: call.id) }
    DispatchQueue.global().async {
        let zone = zones().first { $0.id == id } ?? Zone(id: id, name: "Zone")
        DispatchQueue.main.async {
            guard shown == call.id else { return }
            show(zone, call: call.id)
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
