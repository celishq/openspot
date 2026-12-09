#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `pen/` and its Swift helper. The call that opens the overlay stays
// open while it shows, so its card shows it running and a quit of Openspot closes it. A second press, of the card or of
// the key, reaches this process as a later call and closes it. The process exits once nothing shows Pen and no overlay
// shows.
import AppKit

var overlay: Overlay?
var drawing: Call?
var isAway = false

/// Closes the overlay and ends the call that opened it.
func close() {
    overlay?.close()
    overlay = nil
    if let drawing { Openspot.end(drawing) }
    drawing = nil
    if isAway { exit(0) }
}

Openspot.calls { call in
    Openspot.start(call)
    switch call.word {
    case "draw":
        guard overlay == nil else {
            Openspot.end(call)
            return close()
        }
        drawing = call
        overlay = Overlay {
            overlay = nil
            close()
        }
        overlay?.show()
    default: Openspot.end(call)
    }
} stop: { id in
    if id == drawing?.id { close() }
} event: { event in
    guard event.name == "openspot.panel.away" else { return }
    isAway = true
    if overlay == nil { exit(0) }
}
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
