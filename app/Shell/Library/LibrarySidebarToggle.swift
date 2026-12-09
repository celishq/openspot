import AppKit
import SwiftUI

struct LibrarySidebarToggle: View {
    let isShown: Bool

    var body: some View {
        let words = isShown ? "Hide Sidebar" : "Show Sidebar"
        Button { NSApp.sendAction(#selector(NSSplitViewController.toggleSidebar(_:)), to: nil, from: nil) } label: { Label(words, systemImage: "sidebar.left") }
            .help(words)
            .accessibilityLabel(words)
    }
}
