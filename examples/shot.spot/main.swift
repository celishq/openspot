#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `shot/` and its Swift helper. A press takes a picture with
// `openspot screen shot`, and its call stays open while the editor shows. Closing the editor copies the picture and
// ends the call; a second press of the card reaches this process as a later call and brings the editor to the front.
// The process exits once nothing shows Shot and no editor shows.
import AppKit

var editor: Editor?
var editing: String?
var isAway = false

/// Shows a toast, then ends a call.
func end(_ call: Call, saying text: String) {
    guard !text.isEmpty else { return done(call) }
    Openspot.run(["notify", text], for: call) { _, _, _ in done(call) }
}

/// Ends the call of a press, and exits when nothing shows Shot anymore.
func done(_ call: Call) {
    Openspot.end(call)
    if isAway, editing == nil { exit(0) }
}

/// Takes a picture and opens it in the editor, or ends the call when the person takes none or the call stopped.
func shoot(_ call: Call) {
    editing = call.id
    Openspot.run(["screen", "shot"], for: call) { status, text, fault in
        guard editing == call.id else { return }
        guard status == 0 else {
            editing = nil
            return end(call, saying: fault)
        }
        let path = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else {
            editing = nil
            return done(call)
        }
        let file = URL(fileURLWithPath: path)
        guard let picture = NSImage(contentsOf: file) else {
            editing = nil
            return end(call, saying: "Openspot cannot open \(file.lastPathComponent) to mark it.")
        }
        editor = Editor(picture: picture, file: file) {
            editor = nil
            editing = nil
            Openspot.run(["clipboard", "copy", file.path], for: call) { status, _, fault in
                end(call, saying: status == 0 ? "Copied the picture." : fault)
            }
        }
    }
}

Openspot.calls { call in
    Openspot.start(call)
    switch call.word {
    case "shoot":
        guard editing == nil else {
            editor?.front()
            return Openspot.end(call)
        }
        shoot(call)
    default: Openspot.end(call)
    }
} stop: { id in
    guard id == editing else { return }
    editor?.close()
    editor = nil
    editing = nil
    if isAway { exit(0) }
} event: { event in
    guard event.name == "openspot.panel.away" else { return }
    isAway = true
    if editing == nil { exit(0) }
}
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
