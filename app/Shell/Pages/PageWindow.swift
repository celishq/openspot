import OpenspotCore
import SwiftUI

struct PageWindow<Sidebar: View, Detail: View>: View {
    let title: String
    let query: Binding<String>
    let back: (() -> Void)?
    let forward: (() -> Void)?
    var submit: (() -> Void)?
    @ViewBuilder let sidebar: () -> Sidebar
    @ViewBuilder let detail: (PageScroll) -> Detail
    @State private var scroll = PageScroll()
    @FocusState private var isSearching: Bool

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
        .searchFocused($isSearching)
        .onSubmit(of: .search) { submit?() }
        .background {
            Button("Find") { isSearching = true }
                .keyboardShortcut("f", modifiers: .command)
                .hidden()
        }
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
                PageToolbarTitle(title: title)
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
}

extension PageWindow {
    init<Content: View>(
        title: String,
        page: String,
        visit: Int,
        target: String? = nil,
        query: Binding<String>,
        back: (() -> Void)?,
        forward: (() -> Void)?,
        submit: (() -> Void)? = nil,
        @ViewBuilder sidebar: @escaping () -> Sidebar,
        @ViewBuilder content: @escaping () -> Content
    ) where Detail == PageForm<Content> {
        self.init(title: title, query: query, back: back, forward: forward, submit: submit, sidebar: sidebar) { scroll in
            PageForm(scroll: scroll, page: page, visit: visit, target: target, content: content)
        }
    }
}
