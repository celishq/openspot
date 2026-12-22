#!/usr/bin/env swift
import AppKit

// To-Do List is one process that Openspot keeps from its start to its end, since its sheets lie on the desktop all day. It
// waits for the person and never for a clock.
guard let data = ProcessInfo.processInfo.environment["OPENSPOT_DATA"] else {
    FileHandle.standardError.write(Data("To-Do List runs inside Openspot, which gives it the folder of its sheets.\n".utf8))
    exit(2)
}
MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let desk = Desk(file: URL(fileURLWithPath: data, isDirectory: true).appendingPathComponent("sheets.json"))
    Link.listen { call in
        MainActor.assumeIsolated {
            Link.start(call.id)
            if let look = call.value("setting.look").flatMap(Look.init(rawValue:)) { desk.wear(look) }
            desk.lay()
            switch call.arguments.first {
            case "open": desk.open()
            case "restore": desk.restore()
            default: break
            }
            Link.end(call.id)
        }
    } stop: { _ in
    } end: {
        MainActor.assumeIsolated { desk.save() }
        exit(0)
    }
    signal(SIGTERM, SIG_IGN)
    let term = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
    term.setEventHandler {
        MainActor.assumeIsolated { desk.save() }
        exit(0)
    }
    term.resume()
    withExtendedLifetime((desk, term)) { app.run() }
}
