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
    var hasSidebar = true
    @State private var scroll = PageScroll()
    @FocusState private var isSearching: Bool

    var body: some View {
        HStack(spacing: 0) {
            if hasSidebar {
                VStack(alignment: .leading, spacing: 0) {
                    PageSearchField(query: query, isSearching: $isSearching, submit: submit)
                        .padding(.horizontal, SpotTokens.pageMargin / 2)
                        .frame(height: SpotTokens.pageHeader)
                    sidebar()
                }
                .frame(width: SpotTokens.settingsSidebarIdeal)
                Divider()
            }
            VStack(spacing: 0) {
                HStack(spacing: SpotTokens.pageToolbarTitleGap) {
                    Button { back?() } label: { Image(systemName: "chevron.left") }
                        .disabled(back == nil)
                        .keyboardShortcut("[", modifiers: .command)
                        .help("Back")
                    Button { forward?() } label: { Image(systemName: "chevron.right") }
                        .disabled(forward == nil)
                        .keyboardShortcut("]", modifiers: .command)
                        .help("Forward")
                    PageToolbarTitle(title: title)
                    Spacer(minLength: 0)
                }
                .buttonStyle(.borderless)
                .padding(.horizontal, SpotTokens.pageMargin)
                .frame(height: SpotTokens.pageHeader)
                detail(scroll)
            }
        }
        .background {
            Button("Find") { isSearching = true }
                .keyboardShortcut("f", modifiers: .command)
                .hidden()
        }
    }
}

private struct PageSearchField: View {
    let query: Binding<String>
    let isSearching: FocusState<Bool>.Binding
    let submit: (() -> Void)?

    var body: some View {
        HStack(spacing: SpotTokens.wordsTileGap) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search", text: query)
                .textFieldStyle(.plain)
                .focused(isSearching)
                .onSubmit { submit?() }
        }
        .padding(.horizontal, SpotTokens.wordsTileGap * 2)
        .frame(height: SpotTokens.pageSearch)
        .background(.quaternary, in: Capsule())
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
        hasSidebar: Bool = true,
        @ViewBuilder sidebar: @escaping () -> Sidebar,
        @ViewBuilder content: @escaping () -> Content
    ) where Detail == PageForm<Content> {
        self.init(title: title, query: query, back: back, forward: forward, submit: submit, sidebar: sidebar, detail: { scroll in
            PageForm(scroll: scroll, page: page, visit: visit, target: target, content: content)
        }, hasSidebar: hasSidebar)
    }
}
