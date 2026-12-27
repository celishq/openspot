import SwiftUI

extension ToolbarContent {
    func bare() -> some ToolbarContent {
        if #available(macOS 26.0, *) {
            return sharedBackgroundVisibility(.hidden)
        }
        return self
    }
}
