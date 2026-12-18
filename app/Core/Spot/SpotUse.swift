import Foundation

public enum SpotUse: String, CaseIterable, Codable, Sendable {
    case app, spots, screen, windows, color, clipboard, paste, calendar, reminders, power, network, timer, attachment, context, browser, timeline, bluetooth, display, apps
    case fullAccess = "full-access"
    case clipboardRead = "clipboard-read"
    case account

    static let appOnly: Set<SpotUse> = [.account]

    static func reachesAccountKey(_ uses: Set<SpotUse>, isBuiltIn: Bool) -> Bool {
        isBuiltIn && uses.contains(.account)
    }

    static func runsOutsideTheSandbox(_ uses: Set<SpotUse>) -> Bool {
        uses.contains(.fullAccess)
    }

    static func set(_ words: [String], of name: String) throws -> Set<SpotUse> {
        var uses: Set<SpotUse> = []
        for word in words {
            guard let use = SpotUse(rawValue: word) else {
                let known = allCases.filter { !appOnly.contains($0) }.map(\.rawValue)
                throw SpotError.fault("\(name) has an unknown use in its uses: \(word). Use \(known.dropLast().joined(separator: ", ")) or \(known.last ?? "")")
            }
            uses.insert(use)
        }
        return uses
    }

    public var title: String {
        switch self {
        case .app: "Openspot"
        case .spots: "Other Spots"
        case .screen: "Screen"
        case .windows: "Windows"
        case .color: "Colour Picker"
        case .clipboard: "Clipboard"
        case .clipboardRead: "Clipboard Contents"
        case .paste: "Paste"
        case .calendar: "Calendars"
        case .reminders: "Reminders"
        case .power: "Power"
        case .timer: "Timers"
        case .attachment: "Panel Field"
        case .context: "What You’re Working On"
        case .browser: "Browser"
        case .timeline: "Timeline"
        case .bluetooth: "Bluetooth"
        case .display: "Displays"
        case .apps: "Other Apps"
        case .network: "Network"
        case .fullAccess: "Full Access"
        case .account: "Account Key"
        }
    }

    public var purpose: String {
        switch self {
        case .app: "Change Openspot itself: quit or update it, or change its theme, its keys or the menu bar."
        case .spots: "Add, remove, change or run other spots, read their logs, and read or change their settings."
        case .screen: "Take a picture or a recording of the screen."
        case .windows: "Read and move the windows of other apps."
        case .color: "Pick a colour on the screen."
        case .clipboard: "Copy to the clipboard."
        case .clipboardRead: "Read what you copied."
        case .paste: "Type the clipboard into the front app."
        case .calendar: "Read and add events."
        case .reminders: "Read, add and tick reminders."
        case .power: "Keep the Mac awake with its lid closed."
        case .timer: "Add, list and remove its timers."
        case .attachment: "Put a value in the panel’s field when the panel opens or Tab picks its attachment."
        case .context: "Read what people work on: the front tab, the files selected in Finder and the selected text."
        case .browser: "Open a page in a browser, and close the front tab of a browser."
        case .timeline: "Add to its own timeline and read it back. Only you can pause the timeline or change how long it keeps."
        case .bluetooth: "Read and change the Bluetooth devices near your Mac, such as a lamp."
        case .display: "Turn a display off and on."
        case .apps: "Ask another app to quit."
        case .network: "Reach the network, such as with env.fetch."
        case .fullAccess: "Run outside the sandbox: read and change your files, reach the network and control your other apps, with each permission you gave Openspot."
        case .account: "Sign what you publish with the account key."
        }
    }
}
