import Foundation

public enum EventName {
    public static let frontApp = "openspot.app.front"
    public static let clipboard = "openspot.clipboard.change"
    public static let screenWake = "openspot.screen.wake"
    public static let appUpdate = "openspot.app.update"
    public static let accessChange = "openspot.access.change"
    public static let appLaunch = "openspot.app.launch"
    public static let systemLoad = "openspot.system.load"
    public static let powerChange = "openspot.power.change"
    public static let diskMount = "openspot.disk.mount"
    public static let folderChange = "openspot.folder.change"
    public static let deviceConnect = "openspot.device.connect"
    public static let windowOpen = "openspot.window.open"
    public static let windowClose = "openspot.window.close"
    public static let calendarChange = "openspot.calendar.change"
    public static let remindersChange = "openspot.reminders.change"
    public static let channelMessage = "openspot.channel.message"
    public static let channelRemove = "openspot.channel.remove"
    public static let spotWant = "openspot.spot.want"
    public static let spotChange = "openspot.spot.change"
    public static let spotInstall = "openspot.spot.install"
    public static let storeVerdict = "openspot.store.verdict"
    public static let storeUpdate = "openspot.store.update"
    public static let storeProposal = "openspot.store.proposal"
    public static let macSleep = "openspot.mac.sleep"
    public static let macWake = "openspot.mac.wake"
    public static let displaySleep = "openspot.display.sleep"
    public static let displayWake = "openspot.display.wake"

    public static let sheetOpen = "openspot.sheet.open"
    public static let panelOpen = "openspot.panel.open"
    public static let searchText = "openspot.search.text"
    public static let sheetText = "openspot.sheet.text"
    public static let sheetMore = "openspot.sheet.more"
    public static let attachmentPick = "openspot.attachment.pick"
    public static let settingChange = "openspot.setting.change"

    public static func isName(_ word: String) -> Bool {
        let parts = word.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count > 1, parts.first?.first?.isLetter == true else { return false }
        return parts.allSatisfy { part in
            !part.isEmpty && part.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
        }
    }
}
