import OpenspotCore
import SwiftUI

struct PageForm<Content: View>: View {
    let scroll: PageScroll
    let page: String
    let visit: Int
    let reveal: CGFloat
    let target: String?
    @ViewBuilder let content: () -> Content
    @State private var position = ScrollPosition()

    var body: some View {
        GeometryReader { space in
            ScrollViewReader { proxy in
                Form {
                    content()
                }
                .formStyle(.grouped)
                .contentMargins(.horizontal, max(SpotTokens.pageMargin - SpotTokens.pageFormInset, (space.size.width - SpotTokens.settingsFormWidth) / 2), for: .scrollContent)
                .scrollPosition($position)
                .id(shown)
                .onAppear { show(target, in: proxy) }
                .onChange(of: target) { show(target, in: proxy) }
            }
        }
        .onChange(of: shown) {
            scroll.reset()
            position.scrollTo(y: scroll.offset(of: shown))
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onScrollGeometryChange(for: Bool.self, of: { [reveal] in $0.contentOffset.y + $0.contentInsets.top > reveal }, action: { [scroll] _, isPast in scroll.show(title: isPast) })
        .onScrollGeometryChange(for: Bool.self, of: { $0.contentOffset.y + $0.contentInsets.top > 0 }, action: { [scroll] _, isPast in scroll.show(bar: isPast) })
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }, action: { [scroll, shown] _, offset in scroll.keep(offset, of: shown) })
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentInsets.top }, action: { [scroll] _, height in scroll.take(barHeight: height) })
        .overlay(alignment: .top) { PageScrollBar(scroll: scroll) }
    }

    private var shown: String {
        "\(visit)/\(page)"
    }

    private func show(_ target: String?, in proxy: ScrollViewProxy) {
        guard let target else { return }
        proxy.scrollTo(target, anchor: .center)
    }
}
