#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `confetti/` and its Swift helper. A call plays until the last piece
// leaves the screens, and this process serves each later call while one plays, so it exits once nothing plays and
// nothing shows Confetti, and no process of Confetti runs at rest. The key that plays it is the key
// of Play in its Settings, and its look is the setting `look`, which holds the title or the id of a look.
import AppKit

/// The looks that ship in `looks`, and the person's own in the `looks` folder of the spot's data, by id.
struct Shelf {
    let builtIn = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("looks")
    let mine = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? "").appendingPathComponent("looks")

    /// The id of each look, the person's first when two share an id.
    var ids: [String] {
        var seen: [String] = []
        for folder in [builtIn, mine] {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            for name in names.sorted() where name.hasSuffix(".look") {
                let id = String(name.dropLast(5))
                if !seen.contains(id) { seen.append(id) }
            }
        }
        return seen
    }

    func file(of id: String) -> String {
        let own = mine.appendingPathComponent("\(id).look").path
        return FileManager.default.fileExists(atPath: own) ? own : builtIn.appendingPathComponent("\(id).look").path
    }

    func title(of id: String) -> String {
        let title = Look.read(file(of: id)).0.title
        return title.isEmpty ? id : title
    }

    /// The look that a setting names by its id or its title, or Colorful.
    func chosen(_ setting: String?) -> String {
        guard let setting, !setting.isEmpty else { return "colorful" }
        return ids.first { $0 == setting } ?? ids.first { title(of: $0) == setting } ?? "colorful"
    }
}

let shelf = Shelf()
var plays: [String: Play] = [:]
var isAway = false

/// Plays the look until its last piece leaves, then ends the call. A look that cannot play ends it with a toast.
func play(_ id: String, call: Call) {
    let (look, faults) = Look.read(shelf.file(of: id))
    if let fault = faults.first {
        return Openspot.run(["notify", "\(shelf.title(of: id)) cannot play. \(fault)"], for: call) { _, _, _ in done(call) }
    }
    plays[call.id] = Play(look) {
        plays[call.id] = nil
        done(call)
    }
}

/// Ends a call, and exits when nothing plays and nothing shows Confetti anymore.
func done(_ call: Call) {
    Openspot.end(call)
    if isAway, plays.isEmpty { exit(0) }
}

/// Answers the Look row of Settings: with no value, a form with a choice of each look; with one, keeps it and plays it.
func look(_ call: Call) {
    let picked = call.arguments.dropFirst().first ?? call.value("input.look") ?? ""
    let current = shelf.chosen(call.value("setting.look"))
    guard shelf.ids.contains(picked) else {
        var form = "form=look\ntitle=Look\n\nfield=look\ntype=choice\ntitle=Look\nvalue=\(current)\n"
        for id in shelf.ids { form += "\noption=\(id)\nparent=look\ntitle=\(Openspot.value(shelf.title(of: id)))\n" }
        Openspot.frame(form, for: call)
        return done(call)
    }
    Openspot.run(["setting", "set", "look", shelf.title(of: picked)], for: call) { _, _, _ in
        plays.values.forEach { $0.stop() }
        play(picked, call: call)
    }
}

Openspot.calls { call in
    Openspot.start(call)
    switch call.word {
    case "play": play(shelf.chosen(call.value("setting.look")), call: call)
    case "look": look(call)
    default: done(call)
    }
} stop: { id in
    plays[id]?.stop()
} event: { event in
    guard event.name == "openspot.panel.away" else { return }
    isAway = true
    if plays.isEmpty { exit(0) }
}
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
