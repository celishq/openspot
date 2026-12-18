import Foundation

extension SpotUse {
    private static let accessTable: [SpotUse: (needs: Set<MacAccess>, maybe: Set<MacAccess>)] = {
        let rules = CommandNoun.all.flatMap { $0.verbs.flatMap(\.rules) } + [ReadSources.browserRule, ReadSources.selectionRule, ReadSources.browserAct("")]
        var table: [SpotUse: (needs: Set<MacAccess>, maybe: Set<MacAccess>)] = [:]
        for use in SpotUse.allCases {
            let own = rules.filter { $0.use == use }
            let needs = own.reduce(Set<MacAccess>()) { $0.union($1.needs) }
            let maybe = own.reduce(Set<MacAccess>()) { $0.union($1.mayNeed) }
            table[use] = (needs, maybe.subtracting(needs))
        }
        return table
    }()

    public var needs: Set<MacAccess> {
        Self.accessTable[self]?.needs ?? []
    }

    public var mayNeed: Set<MacAccess> {
        Self.accessTable[self]?.maybe ?? []
    }

    public var owner: UseOwner? {
        switch self {
        case .app, .spots, .timer, .attachment, .timeline, .account: .openspot
        case .calendar: .app("com.apple.iCal")
        case .reminders: .app("com.apple.reminders")
        case .browser: .browser
        case .screen, .windows, .color, .clipboard, .clipboardRead, .paste, .power, .bluetooth, .display, .apps, .context, .network, .fullAccess: nil
        }
    }

    public var symbol: String {
        switch self {
        case .app: "app.badge"
        case .spots: "square.grid.2x2.fill"
        case .screen: MacAccess.screen.symbol
        case .windows: "macwindow.on.rectangle"
        case .color: "eyedropper"
        case .clipboard: "doc.on.clipboard.fill"
        case .clipboardRead: "doc.on.clipboard"
        case .paste: "keyboard.fill"
        case .calendar: MacAccess.calendars.symbol
        case .reminders: MacAccess.reminders.symbol
        case .power: "bolt.fill"
        case .timer: "timer"
        case .attachment: "paperclip"
        case .context: "doc.text.magnifyingglass"
        case .browser: "safari.fill"
        case .timeline: "clock.arrow.circlepath"
        case .bluetooth: MacAccess.bluetooth.symbol
        case .display: "display"
        case .apps: "xmark.app.fill"
        case .network: "network"
        case .account: "key.fill"
        case .fullAccess: "exclamationmark.shield.fill"
        }
    }
}
