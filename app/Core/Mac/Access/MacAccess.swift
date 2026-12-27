import Foundation

public enum MacAccess: String, CaseIterable, Sendable {
    case accessibility, automation, screen, calendars, reminders, camera, microphone, input, bluetooth, helper

    public init?(pane: URL) {
        guard let found = Self.allCases.first(where: { $0.pane == pane }) else { return nil }
        self = found
    }

    private var facts: (title: String, symbol: String, tint: UInt32, purpose: String) {
        switch self {
        case .accessibility: ("Accessibility", "accessibility", 0x1A7DF5, "Reads selected text, types for you and moves windows.")
        case .automation: ("Automation", "gearshape.2.fill", 0x8F8F94, "Reads the current browser tab and the files selected in Finder.")
        case .screen: ("Screen Recording", "record.circle", 0xA64FF0, "Takes screenshots and screen recordings.")
        case .calendars: ("Calendars", "calendar", 0xFF3B30, "Shows your events and adds new ones when you ask.")
        case .reminders: ("Reminders", "list.bullet", 0xFF9400, "Shows your reminders, adds new ones and checks them off.")
        case .camera: ("Camera", "camera.fill", 0x30A36B, "Adds your camera to a screen recording.")
        case .microphone: ("Microphone", "mic.fill", 0xFF2E54, "Adds your voice to a screen recording.")
        case .input: ("Input Monitoring", "keyboard.fill", 0x636366, "Shows your keystrokes and clicks in a screen recording.")
        case .bluetooth: ("Bluetooth", "dot.radiowaves.left.and.right", 0x007AFF, "Reads and changes the Bluetooth devices a spot names.")
        case .helper: ("Keep-awake helper", "cup.and.saucer.fill", 0xF5B500, "Keeps your Mac awake with the lid closed.")
        }
    }

    public var title: String { facts.title }
    public var symbol: String { facts.symbol }
    public var tint: UInt32 { facts.tint }
    public var purpose: String { facts.purpose }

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

    public var ask: AccessAsk {
        switch self {
        case .screen: .restart
        case .accessibility, .helper: .settings
        default: .question
        }
    }

    public var takesDrop: Bool {
        self == .accessibility || self == .screen || self == .input
    }

    var mayStartProcess: Bool {
        self == .bluetooth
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

    public static func names(_ accesses: [MacAccess]) -> String {
        let titles = accesses.map(\.title)
        guard titles.count > 1 else { return titles.first ?? "" }
        return titles.dropLast().joined(separator: ", ") + " and " + titles[titles.count - 1]
    }
}
