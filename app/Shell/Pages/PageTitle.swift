import OpenspotCore
import SwiftUI

enum PageTitle {
    case heading, lead, header, hero, card

    static let linkURL = URL(string: "openspot-page:link")

    var reveal: CGFloat {
        switch self {
        case .heading: SpotTokens.settingsHeadingReveal
        case .lead: SpotTokens.settingsHeadingReveal
        case .header, .card: SpotTokens.settingsTitleReveal
        case .hero: SpotTokens.settingsCardReveal
        }
    }
}
