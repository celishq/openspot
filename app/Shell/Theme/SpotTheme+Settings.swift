import AppKit
import OpenspotCore
import SwiftUI

extension SpotTheme {
    static let settingsRim = 0.08
    static let settingsQuietFill = 0.06
    static let settingsKeyClash = Color.red
    static let settingsKeyInk = Color.white
    static let settingsQuieterFill = 0.04
    static let settingsCapRim = 0.3
    static let settingsStepFill = 0.12
    static let settingsTarget = 0.15
    static let settingsChipFill = 0.16
    static let settingsBadge = Color.red
    static let settingsBadgeInk = Color.white
    static let settingsTileInk = Color.white
    static let settingsLate = Color.orange
    static let settingsClash = Color.red
    static let settingsDone = Color.green
    static let settingsAccountTile = Color.gray
    static let settingsBarFade = [Color.black, Color.clear]
    static let settingsSelection = Color(nsColor: .controlAccentColor)
    static let settingsLookWall = 0.35
    static let settingsPlaceOff = 0.6
    static let settingsLookCards = [("plus.forwardslash.minus", "Calculator"), ("face.smiling", "Emoji"), ("cloud.sun.fill", "Weather"), ("moon.fill", "Focus"), ("cup.and.saucer.fill", "Caffeinate"), ("calendar", "Agenda"), ("party.popper", "Confetti"), ("doc.on.clipboard", "Clipboard")]

    static let settingsSpotColours: [Color] = [.blue, .indigo, .purple, .pink, .red, .orange, .yellow, .green, .mint, .teal, .cyan, .brown, .gray]

    static let playgroundBlock = Color.blue
    static let playgroundExample = Color.orange
    static let playgroundMine = Color.green

    static let storeMine = Color.blue
    static let storeDropFill = 0.25

    static let storeFolder = Color.gray
    static let storeGitHub = Color(white: 0.15)

    static func storeSource(_ source: StoreSource) -> Color {
        source.isBuiltIn ? .purple : source.link == nil ? storeFolder : storeGitHub
    }


    static func settingsSpot(_ id: String) -> Color {
        settingsSpotColours[id.unicodeScalars.reduce(0) { $0 + Int($1.value) } % settingsSpotColours.count]
    }

    static func settings(_ section: SettingsPage.Section) -> Color {
        switch section {
        case .attention: .orange
        case .access: .blue
        case .look: Color(white: 0.15)
        case .general: .gray
        case .keyboard: .indigo
        case .contextMenu: .teal
        }
    }

    static func settings(_ access: MacAccess) -> Color {
        Color(rgb: access.tint)
    }

    static func settings(_ status: AccessStatus) -> Color {
        switch status {
        case .denied: .red
        case .unasked: .orange
        default: .secondary
        }
    }

    static func settingsState(_ readiness: SpotReadiness) -> Color {
        readiness == .ready ? settingsDone : settingsLate
    }

    static func settingsTone(_ tone: Remark.Tone) -> Color {
        switch tone {
        case .good: .green
        case .warn: .orange
        case .bad: .red
        case .quiet: .secondary
        }
    }
}
