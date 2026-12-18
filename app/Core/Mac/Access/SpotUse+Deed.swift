import Foundation

extension SpotUse {
    var isAboutYourData: Bool {
        switch self {
        case .fullAccess, .screen, .windows, .color, .clipboardRead, .calendar, .reminders, .context, .browser, .network, .account: true
        case .app, .spots, .clipboard, .paste, .power, .bluetooth, .display, .apps, .timer, .attachment, .timeline: false
        }
    }

    var row: SpotCanDo.Row {
        if SpotReach.readingUses.contains(self) || self == .color { return .reads }
        return SpotReach.sendingUses.contains(self) ? .sends : .also
    }

    var object: String? {
        switch self {
        case .clipboardRead: "your clipboard"
        case .screen: "your screen"
        case .context: "what you're working on"
        case .calendar: "your calendars"
        case .reminders: "your reminders"
        case .windows: "your windows"
        case .color: "colours on your screen"
        case .network: "any site"
        case .browser: "your browser"
        case .paste: "the front app"
        default: nil
        }
    }

    var deed: String {
        switch self {
        case .app: "Changes Openspot itself"
        case .spots: "Runs and changes your other spots"
        case .screen: "Takes pictures of your screen"
        case .windows: "Reads and moves your windows"
        case .color: "Picks colours on your screen"
        case .clipboard: "Copies to your clipboard"
        case .clipboardRead: "Reads your clipboard"
        case .paste: "Types into the front app"
        case .calendar: "Reads and adds events in your calendars"
        case .reminders: "Reads and changes your reminders"
        case .power: "Keeps your Mac awake"
        case .bluetooth: "Reads and changes your Bluetooth devices"
        case .display: "Turns your displays off and on"
        case .apps: "Quits your other apps"
        case .timer: "Keeps its own timers"
        case .attachment: "Fills the panel’s search field"
        case .context: "Reads what you’re working on"
        case .browser: "Opens and closes browser tabs"
        case .timeline: "Keeps its own timeline"
        case .network: "Reaches the internet"
        case .fullAccess: "Full access"
        case .account: "Signs with your account key"
        }
    }
}
