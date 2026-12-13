import Foundation

public enum MacAccess: String, CaseIterable, Sendable {
    case accessibility, automation, screen, calendars, reminders, camera, microphone, input, bluetooth, helper

    public init?(pane: URL) {
        guard let found = Self.allCases.first(where: { $0.pane == pane }) else { return nil }
        self = found
    }

    public var title: String {
        switch self {
        case .accessibility: "Accessibility"
        case .automation: "Automation"
        case .screen: "Screen Recording"
        case .calendars: "Calendars"
        case .reminders: "Reminders"
        case .camera: "Camera"
        case .microphone: "Microphone"
        case .input: "Input Monitoring"
        case .bluetooth: "Bluetooth"
        case .helper: "Keep-awake helper"
        }
    }

    public var place: String {
        switch self {
        case .screen: "Privacy & Security › Screen & System Audio Recording"
        case .helper: "General › Login Items & Extensions"
        default: "Privacy & Security › \(title)"
        }
    }

    public var pane: URL? {
        switch self {
        case .helper: URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")
        default: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(anchor)")
        }
    }

    public var needsRestart: Bool {
        self == .screen
    }

    public var opensSettings: Bool {
        self == .accessibility || self == .screen || self == .helper
    }

    public var symbol: String {
        switch self {
        case .accessibility: "accessibility"
        case .automation: "gearshape.2.fill"
        case .screen: "record.circle"
        case .calendars: "calendar"
        case .reminders: "list.bullet"
        case .camera: "camera.fill"
        case .microphone: "mic.fill"
        case .input: "keyboard.fill"
        case .bluetooth: "dot.radiowaves.left.and.right"
        case .helper: "cup.and.saucer.fill"
        }
    }

    public var tint: UInt32 {
        switch self {
        case .accessibility: 0x1A7DF5
        case .automation: 0x8F8F94
        case .screen: 0xA64FF0
        case .calendars: 0xFF3B30
        case .reminders: 0xFF9400
        case .camera: 0x30A36B
        case .microphone: 0xFF2E54
        case .input: 0x636366
        case .bluetooth: 0x007AFF
        case .helper: 0xF5B500
        }
    }

    var switchLine: String? {
        opensSettings ? "Turn on Openspot in System Settings › \(place)." : nil
    }

    private var wish: (verb: String, object: String) {
        switch self {
        case .accessibility: ("control", "Mac")
        case .automation: ("control", "browser and Finder")
        case .screen: ("record", "screen")
        case .calendars: ("access", "calendars")
        case .reminders: ("access", "reminders")
        case .camera: ("use", "camera")
        case .microphone: ("use", "microphone")
        case .input: ("monitor", "keyboard and mouse")
        case .bluetooth: ("use", "Bluetooth devices")
        case .helper: ("keep", "Mac awake")
        }
    }

    public static func wish(_ accesses: [MacAccess]) -> String {
        var groups: [(verb: String, objects: [String])] = []
        for access in accesses {
            let (verb, object) = access.wish
            if let index = groups.firstIndex(where: { $0.verb == verb }) { groups[index].objects.append(object) } else { groups.append((verb, [object])) }
        }
        let phrases = groups.map { "\($0.verb) your \(joined($0.objects))" }
        guard phrases.count > 1, groups.count > 2 || groups.contains(where: { $0.objects.count > 1 }) else { return joined(phrases) }
        return phrases.dropLast().joined(separator: ", ") + ", and " + phrases[phrases.count - 1]
    }

    private static func joined(_ words: [String]) -> String {
        guard words.count > 1 else { return words.first ?? "" }
        return words.dropLast().joined(separator: ", ") + " and " + words[words.count - 1]
    }

    private var anchor: String {
        switch self {
        case .screen: "ScreenCapture"
        case .input: "ListenEvent"
        default: title
        }
    }

    public static let about = [
        SettingsFact("Asked once", "plus.app", detail: "You’re asked when you add or update a spot."),
        SettingsFact("Only what it lists", "checklist", detail: "A spot gets only the permissions it lists. Anything else is refused."),
        SettingsFact("Through Openspot", "lock.shield", detail: "macOS gives permission to Openspot, which passes it only to the spots that need it."),
        SettingsFact("Yours to turn off", "hand.raised", detail: "Turn off a spot to stop it, or turn off a permission in System Settings to stop every spot.")
    ]

    public var purpose: String {
        switch self {
        case .accessibility: "Reads selected text, types for you and moves windows."
        case .automation: "Reads the current browser tab and the files selected in Finder."
        case .screen: "Takes screenshots and screen recordings."
        case .calendars: "Shows your events and adds new ones when you ask."
        case .reminders: "Shows your reminders, adds new ones and checks them off."
        case .camera: "Adds your camera to a screen recording."
        case .microphone: "Adds your voice to a screen recording."
        case .input: "Shows your keystrokes and clicks in a screen recording."
        case .bluetooth: "Reads and changes the Bluetooth devices a spot names."
        case .helper: "Keeps your Mac awake with the lid closed."
        }
    }

    public static func names(_ accesses: [MacAccess]) -> String {
        let titles = accesses.map(\.title)
        guard titles.count > 1 else { return titles.first ?? "" }
        return titles.dropLast().joined(separator: ", ") + " and " + titles[titles.count - 1]
    }
}
