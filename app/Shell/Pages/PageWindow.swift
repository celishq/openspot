import OpenspotCore
import SwiftUI

struct PageWindow<Sidebar: View, Detail: View>: View {
    let title: String
    var isTitleFixed = false
    let query: Binding<String>
    let back: (() -> Void)?
    let forward: (() -> Void)?
    @ViewBuilder let sidebar: () -> Sidebar
    @ViewBuilder let detail: (PageScroll) -> Detail
    @State private var scroll = PageScroll()

    var body: some View {
        NavigationSplitView {
            sidebar()
                .navigationSplitViewColumnWidth(min: SpotTokens.settingsSidebarMin, ideal: SpotTokens.settingsSidebarIdeal, max: SpotTokens.settingsSidebarMax)
                .toolbar(removing: .sidebarToggle)
        } detail: {
            detail(scroll)
                .navigationSplitViewColumnWidth(min: SpotTokens.settingsPageMinWidth, ideal: SpotTokens.settingsWindowSize.width - SpotTokens.settingsSidebarIdeal)
        }
        .navigationSplitViewStyle(.balanced)
        .navigationTitle(title)
        .searchable(text: query, placement: .sidebar, prompt: "Search")
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button { back?() } label: { Image(systemName: "chevron.left") }
                    .disabled(back == nil)
                    .keyboardShortcut("[", modifiers: .command)
                    .help("Back")
                Button { forward?() } label: { Image(systemName: "chevron.right") }
                    .disabled(forward == nil)
                    .keyboardShortcut("]", modifiers: .command)
                    .help("Forward")
            }
            ToolbarItem(placement: .navigation) {
                PageToolbarTitle(scroll: scroll, title: title, isFixed: isTitleFixed)
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
}

extension PageWindow {
    init<Content: View>(
        title: String,
        isTitleFixed: Bool = false,
        page: String,
        visit: Int,
        reveal: CGFloat,
        target: String? = nil,
        query: Binding<String>,
        back: (() -> Void)?,
        forward: (() -> Void)?,
        @ViewBuilder sidebar: @escaping () -> Sidebar,
        @ViewBuilder content: @escaping () -> Content
    ) where Detail == PageForm<Content> {
        self.init(title: title, isTitleFixed: isTitleFixed, query: query, back: back, forward: forward, sidebar: sidebar) { scroll in
            PageForm(scroll: scroll, page: page, visit: visit, reveal: reveal, target: target, content: content)
        }
    }
}
