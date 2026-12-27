import SwiftUI

struct SpotToolbarSpace: ToolbarContent {
    var body: some ToolbarContent {
        if #available(macOS 26.0, *) {
            return ToolbarSpacer(.flexible)
        }
        return ToolbarItem { Spacer() }
    }
}
