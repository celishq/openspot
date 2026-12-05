import OpenspotCore
import SwiftUI

enum PageTitle {
    case heading, lead, header, hero

    static let linkURL = URL(string: "openspot-page:link")

    var reveal: CGFloat {
        switch self {
        case .heading: SpotTokens.settingsHeadingReveal
        case .lead: SpotTokens.settingsHeadingReveal
        case .header: SpotTokens.settingsTitleReveal
        case .hero: SpotTokens.settingsCardReveal
        }
    }
}
