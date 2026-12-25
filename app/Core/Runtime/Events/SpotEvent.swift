import Foundation

public struct SpotEvent: Equatable, Sendable {
    public let name: String
    public let takesValue: Bool
    public let words: String?
    public let days: Int?
    public let runsAlone: Bool
    let needs: SpotUse?

    init(name: String, takesValue: Bool, words: String?, days: Int? = nil, runsAlone: Bool = false, needs: SpotUse? = nil) {
        self.name = name
        self.takesValue = takesValue
        self.words = words
        self.days = days
        self.runsAlone = runsAlone
        self.needs = needs
    }

    public static let all = [
        SpotEvent(name: EventName.panelOpen, takesValue: true, words: "when the panel opens"),
        SpotEvent(name: EventName.sheetOpen, takesValue: false, words: nil),
        SpotEvent(name: EventName.spotWant, takesValue: false, words: "when it first shows"),
        SpotEvent(name: EventName.sheetText, takesValue: false, words: nil),
        SpotEvent(name: EventName.sheetMore, takesValue: false, words: nil),
        SpotEvent(name: EventName.clipboard, takesValue: false, words: "when you copy"),
        SpotEvent(name: EventName.frontApp, takesValue: true, words: "when you switch apps"),
        SpotEvent(name: EventName.appUpdate, takesValue: true, words: "when Openspot has an update for you"),
        SpotEvent(name: EventName.accessChange, takesValue: true, words: "when you give a permission of macOS"),
        SpotEvent(name: EventName.appLaunch, takesValue: false, words: "when Openspot starts"),
        SpotEvent(name: EventName.spotInstall, takesValue: false, words: "when you install it"),
        SpotEvent(name: EventName.storeVerdict, takesValue: true, words: "when an admin approves or rejects a release of your spot"),
        SpotEvent(name: EventName.storeUpdate, takesValue: true, words: "when the Store has an update of your spots"),
        SpotEvent(name: EventName.storeProposal, takesValue: false, words: "when someone proposes a release to the Store"),
        SpotEvent(name: EventName.screenWake, takesValue: false, words: "when the screen wakes"),
        SpotEvent(name: EventName.systemLoad, takesValue: false, words: "every 5 seconds"),
        SpotEvent(name: EventName.powerChange, takesValue: true, words: "when the power changes"),
        SpotEvent(name: EventName.diskMount, takesValue: true, words: "when a disk mounts"),
        SpotEvent(name: EventName.deviceConnect, takesValue: true, words: "when a USB device connects"),
        SpotEvent(name: EventName.calendarChange, takesValue: false, words: "when an event of your calendars changes", days: 14),
        SpotEvent(name: EventName.remindersChange, takesValue: false, words: "when a reminder changes", days: 14),
        SpotEvent(name: EventName.folderChange, takesValue: true, words: "when a folder you chose for it changes", runsAlone: true),
        SpotEvent(name: EventName.windowOpen, takesValue: true, words: "when a window of an app opens", runsAlone: true, needs: .windows),
        SpotEvent(name: EventName.windowClose, takesValue: true, words: "when a window of an app closes", runsAlone: true, needs: .windows),
        SpotEvent(name: EventName.channelMessage, takesValue: true, words: "when a message comes to a channel you picked", runsAlone: true),
        SpotEvent(name: EventName.channelRemove, takesValue: false, words: "when a sender takes a message back", runsAlone: true),
        SpotEvent(name: EventName.macSleep, takesValue: false, words: "before the Mac sleeps", runsAlone: true, needs: .power),
        SpotEvent(name: EventName.macWake, takesValue: false, words: "when the Mac wakes", runsAlone: true),
        SpotEvent(name: EventName.displaySleep, takesValue: true, words: "when a display goes dark", runsAlone: true),
        SpotEvent(name: EventName.displayWake, takesValue: true, words: "when a display lights", runsAlone: true),
    ]

    public static func named(_ name: String) -> SpotEvent? {
        all.first { $0.name == name }
    }
}
