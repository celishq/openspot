import AppKit
import OpenspotCore
import SwiftUI

struct UseOwnerTile: View {
    let owner: UseOwner
    let fallback: SettingsTile
    @State private var path: String?
    @State private var isLookedUp = false

    var body: some View {
        if owner == .openspot {
            AppIconTile(side: fallback.side)
        } else {
            Group {
                if let path {
                    SpotNativeIcon(path: path, size: fallback.side / (1 - 2 * SpotTokens.appIconMargin))
                        .frame(width: fallback.side, height: fallback.side)
                        .clipShape(SpotRoundShape(radius: fallback.side * SpotTokens.settingsTileCorner))
                } else if isLookedUp {
                    fallback
                } else {
                    Color.clear.frame(width: fallback.side, height: fallback.side)
                }
            }
            .task(id: owner) {
                let owner = owner
                path = await Task.detached { Self.path(of: owner) }.value
                isLookedUp = true
            }
        }
    }

    private nonisolated static func path(of owner: UseOwner) -> String? {
        let url: URL? = switch owner {
        case .openspot: nil
        case .app(let id): NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        case .browser: URL(string: "https://openspot.sh").flatMap(NSWorkspace.shared.urlForApplication(toOpen:))
        }
        return url?.path
    }
}
