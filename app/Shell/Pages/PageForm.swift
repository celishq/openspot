import OpenspotCore
import SwiftUI

struct PageForm<Content: View>: View {
    let scroll: PageScroll
    let page: String
    let visit: Int
    let target: String?
    var width = SpotTokens.pageFormWidth
    @ViewBuilder let content: () -> Content
    @State private var position = ScrollPosition()
    @Environment(\.spotPageMargin) private var margin
    @Environment(\.spotPageBar) private var showsBar

    var body: some View {
        GeometryReader { space in
            ScrollViewReader { proxy in
                Form {
                    content()
                }
                .formStyle(.grouped)
                .environment(\.pageHeight, space.size.height)
                .contentMargins(.horizontal, max(margin - SpotTokens.pageFormInset, (space.size.width - width) / 2), for: .scrollContent)
                .scrollPosition($position)
                .id(showsBar ? shown : "")
                .onAppear { show(target, in: proxy, at: .center) }
                .onChange(of: target) { show(target, in: proxy, at: nil) }
            }
        }
        .onChange(of: shown) {
            scroll.reset()
            position.scrollTo(y: scroll.offset(of: shown))
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onScrollGeometryChange(for: Bool.self, of: { $0.contentOffset.y + $0.contentInsets.top > 0 }, action: { [scroll, showsBar] _, isPast in if showsBar { scroll.show(bar: isPast) } })
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }, action: { [scroll, shown] _, offset in scroll.keep(offset, of: shown) })
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentInsets.top }, action: { [scroll, showsBar] _, height in if showsBar { scroll.take(barHeight: height) } })
        .overlay(alignment: .top) {
            if showsBar {
                PageScrollBar(scroll: scroll)
            }
        }
    }

    private var shown: String {
        "\(visit)/\(page)"
    }

    private func show(_ target: String?, in proxy: ScrollViewProxy, at anchor: UnitPoint?) {
        guard let target else { return }
        proxy.scrollTo(target, anchor: anchor)
        DispatchQueue.main.async { proxy.scrollTo(target, anchor: anchor) }
    }
}

extension EnvironmentValues {
    @Entry var pageHeight: CGFloat = 0
}
