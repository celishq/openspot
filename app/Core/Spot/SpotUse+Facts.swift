import Foundation

extension SpotUse {
    var facts: UseFacts {
        switch self {
        case .app: UseFacts(
            title: "Openspot", purpose: "Change Openspot itself: quit or update it, or change its theme, its keys or the menu bar.",
            deed: "Changes Openspot itself", symbol: "app.badge", owner: .openspot, object: nil, row: .also
        )
        case .spots: UseFacts(
            title: "Other Spots", purpose: "Add, remove, change or run other spots, read their logs, and read or change their settings.",
            deed: "Runs and changes your other spots", symbol: "square.grid.2x2.fill", owner: .openspot, object: nil, row: .also
        )
        case .screen: UseFacts(
            title: "Screen", purpose: "Take a picture of the screen.",
            deed: "Takes pictures of your screen", symbol: MacAccess.screen.symbol, owner: nil, object: "your screen", row: .reads
        )
        case .record: UseFacts(
            title: "Recording", purpose: "Record the screen, with the microphone, the camera or the keys when it names them.",
            deed: "Records your screen", symbol: "record.circle", owner: nil, object: "your screen", row: .reads
        )
        case .windows: UseFacts(
            title: "Windows", purpose: "Read and move the windows of other apps.",
            deed: "Reads and moves your windows", symbol: "macwindow.on.rectangle", owner: nil, object: "your windows", row: .reads
        )
        case .color: UseFacts(
            title: "Colour Picker", purpose: "Pick a colour on the screen.",
            deed: "Picks colours on your screen", symbol: "eyedropper", owner: nil, object: "colours on your screen", row: .reads
        )
        case .clipboard: UseFacts(
            title: "Clipboard", purpose: "Copy to the clipboard.",
            deed: "Copies to your clipboard", symbol: "doc.on.clipboard.fill", owner: nil, object: nil, row: .also
        )
        case .clipboardRead: UseFacts(
            title: "Clipboard Contents", purpose: "Read what you copied.",
            deed: "Reads your clipboard", symbol: "doc.on.clipboard", owner: nil, object: "your clipboard", row: .reads
        )
        case .paste: UseFacts(
            title: "Paste", purpose: "Type the clipboard into the front app.",
            deed: "Types into the front app", symbol: "keyboard.fill", owner: nil, object: "the front app", row: .sends
        )
        case .calendar: UseFacts(
            title: "Calendars", purpose: "Read and add events.",
            deed: "Reads and adds events in your calendars", symbol: MacAccess.calendars.symbol, owner: .app("com.apple.iCal"), object: "your calendars", row: .reads
        )
        case .reminders: UseFacts(
            title: "Reminders", purpose: "Read, add and tick reminders.",
            deed: "Reads and changes your reminders", symbol: MacAccess.reminders.symbol, owner: .app("com.apple.reminders"), object: "your reminders", row: .reads
        )
        case .power: UseFacts(
            title: "Power", purpose: "Keep the Mac awake with its lid closed.",
            deed: "Keeps your Mac awake", symbol: "bolt.fill", owner: nil, object: nil, row: .also
        )
        case .timer: UseFacts(
            title: "Timers", purpose: "Add, list and remove its timers.",
            deed: "Keeps its own timers", symbol: "timer", owner: .openspot, object: nil, row: .also
        )
        case .attachment: UseFacts(
            title: "Panel Field", purpose: "Put a value in the panel’s field when the panel opens or Tab picks its attachment.",
            deed: "Fills the panel’s search field", symbol: "paperclip", owner: .openspot, object: nil, row: .also
        )
        case .context: UseFacts(
            title: "What You’re Working On", purpose: "Read what people work on: the front tab, the files selected in Finder and the selected text.",
            deed: "Reads what you’re working on", symbol: "doc.text.magnifyingglass", owner: nil, object: "what you're working on", row: .reads
        )
        case .browser: UseFacts(
            title: "Browser", purpose: "Open a page in a browser, and close the front tab of a browser.",
            deed: "Opens and closes browser tabs", symbol: "safari.fill", owner: .browser, object: "your browser", row: .sends
        )
        case .timeline: UseFacts(
            title: "Timeline", purpose: "Add to its own timeline and read it back. Only you can pause the timeline or change how long it keeps.",
            deed: "Keeps its own timeline", symbol: "clock.arrow.circlepath", owner: .openspot, object: nil, row: .also
        )
        case .bluetooth: UseFacts(
            title: "Bluetooth", purpose: "Read and change the Bluetooth devices near your Mac, such as a lamp.",
            deed: "Reads and changes your Bluetooth devices", symbol: MacAccess.bluetooth.symbol, owner: nil, object: nil, row: .also
        )
        case .display: UseFacts(
            title: "Displays", purpose: "Turn a display off and on.",
            deed: "Turns your displays off and on", symbol: "display", owner: nil, object: nil, row: .also
        )
        case .apps: UseFacts(
            title: "Other Apps", purpose: "Ask another app to quit.",
            deed: "Quits your other apps", symbol: "xmark.app.fill", owner: nil, object: nil, row: .also
        )
        case .overlay: UseFacts(
            title: "Its Own Window", purpose: "Show its own window over your screen, which takes your clicks and keys.",
            deed: "Shows its own window over your screen", symbol: "macwindow", owner: nil, object: nil, row: .also
        )
        case .network: UseFacts(
            title: "Network", purpose: "Reach the network, such as with env.fetch.",
            deed: "Reaches the internet", symbol: "network", owner: nil, object: "any site", row: .sends
        )
        case .fullAccess: UseFacts(
            title: "Full Access", purpose: "Run outside the sandbox: read and change your files, reach the network and control your other apps, with each permission you gave Openspot.",
            deed: "Full access", symbol: "exclamationmark.shield.fill", owner: nil, object: nil, row: .also
        )
        case .account: UseFacts(
            title: "Account Key", purpose: "Sign what you publish with the account key.",
            deed: "Signs with your account key", symbol: "key.fill", owner: .openspot, object: nil, row: .also
        )
        }
    }

    public var title: String { facts.title }
    public var purpose: String { facts.purpose }
    public var symbol: String { facts.symbol }
    public var owner: UseOwner? { facts.owner }
    var deed: String { facts.deed }
    var object: String? { facts.object }
    var row: SpotCanDo.Row { facts.row }
}
