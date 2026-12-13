import AppKit
import OpenspotCore

extension OpenspotApp: MacService {
    func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    func copy(_ file: URL) {
        SpotClipboard.write([file as NSURL])
    }

    func allows(_ reason: String) async -> Bool {
        await unlock.allows(reason)
    }
}
