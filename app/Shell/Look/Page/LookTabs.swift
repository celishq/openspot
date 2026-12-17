import Observation
import OpenspotCore
import SwiftUI

@MainActor @Observable
final class LookTabs {
    static let shared = LookTabs()

    var panel = LookTab.picture
    var card = LookTab.picture

    func tab(of target: LookTarget) -> LookTab {
        target == .panel ? panel : card
    }

    func choose(_ tab: LookTab, for target: LookTarget) {
        if target == .panel { panel = tab } else { card = tab }
    }
}
