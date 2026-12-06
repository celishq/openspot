import OpenspotCore
import SwiftUI

enum PageTitle {
    case heading, lead, card

    static let linkURL = URL(string: "openspot-page:link")

    var reveal: CGFloat {
        switch self {
        case .heading: SpotTokens.settingsHeadingReveal
        case .lead: SpotTokens.settingsHeadingReveal
        case .card: SpotTokens.settingsTitleReveal
        }
    }
}
