import OpenspotCore
import SwiftUI

struct PageForm<Content: View>: View {
    let scroll: PageScroll
    let page: String
    let visit: Int
    let target: String?
    @ViewBuilder let content: () -> Content
    @State private var position = ScrollPosition()

    var body: some View {
        GeometryReader { space in
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: SpotTokens.pageGroupGap) {
                        ForEach(sections: content()) { PageGroup(section: $0) }
                    }
                    .padding(.vertical, SpotTokens.pageFormInset)
                }
                .contentMargins(.horizontal, max(SpotTokens.pageMargin, (space.size.width - SpotTokens.settingsFormWidth) / 2 + SpotTokens.pageFormInset), for: .scrollContent)
                .scrollPosition($position)
                .id(shown)
                .onAppear { show(target, in: proxy, at: .center) }
                .onChange(of: target) { show(target, in: proxy, at: nil) }
            }
        }
        .onChange(of: shown) {
            scroll.reset()
            position.scrollTo(y: scroll.offset(of: shown))
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onScrollGeometryChange(for: Bool.self, of: { $0.contentOffset.y + $0.contentInsets.top > 0 }, action: { [scroll] _, isPast in scroll.show(bar: isPast) })
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }, action: { [scroll, shown] _, offset in scroll.keep(offset, of: shown) })
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentInsets.top }, action: { [scroll] _, height in scroll.take(barHeight: height) })
        .overlay(alignment: .top) { PageScrollBar(scroll: scroll) }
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
