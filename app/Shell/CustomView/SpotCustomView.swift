import OpenspotCore
import SwiftUI

struct SpotCustomView: View, @MainActor Equatable {
    let source: String
    let values: [String: [String]]
    var items: [[String]] = []
    let card: SpotSize
    var room: CGSize?
    var answers = 0
    var selection: String?
    var date: Date?
    let views: SpotViews
    var send: ((String) -> Void)?
    var namesCard = false
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotViewPlace) private var place
    @Environment(\.spotIsHeld) private var isHeld
    @Environment(\.spotIsOnSolid) private var isOnSolid
    @Environment(\.spotSurfaceEdge) private var surface
    @Environment(\.colorScheme) private var scheme

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.source == rhs.source && lhs.values == rhs.values && lhs.items == rhs.items && lhs.card == rhs.card && lhs.room == rhs.room && lhs.answers == rhs.answers && lhs.selection == rhs.selection && lhs.date == rhs.date && lhs.views === rhs.views
            && lhs.namesCard == rhs.namesCard && (lhs.send == nil) == (rhs.send == nil)
    }

    private var size: CGSize {
        room ?? CGSize(width: SpotTokens.width(columns: card.columns), height: SpotTokens.height(rows: card.rows))
    }

    private var corner: CGFloat {
        room == nil ? SurfaceEdge(card: card).radius : surface.inner().radius
    }

    var body: some View {
        content
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipShape(SpotRoundShape(radius: corner))
            .allowsHitTesting(send != nil)
            .spotLoad(id: isHeld ? nil : loadKey, isDue: isBuilding) {
                if !isHeld { await views.load(source) }
            }
    }

    private var isBuilding: Bool {
        if case .building = views.phase(of: source) { true } else { false }
    }

    private var loadKey: String? {
        var hasFailed = false
        if case .failed = views.phase(of: source) { hasFailed = true }
        return "\(source)\n\(date?.timeIntervalSince1970 ?? 0)\n\(date == nil || hasFailed ? isShown : true)"
    }

    private var tipView: (String) -> AnyView {
        { text in AnyView(SpotTipPill(text: text)) }
    }

    private var mediaView: (String) -> AnyView {
        { [view = source] source in AnyView(SpotMedia(source: source, view: view)) }
    }

    private var close: () -> Void {
        let place = place
        return { MainActor.assumeIsolated { place.close() } }
    }

    private var bodyTime: (Duration) -> Void {
        let place = place
        let source = source
        return { time in MainActor.assumeIsolated { place.drew(source, in: time) } }
    }

    private var input: [String: Any] {
        [
            "isShown": place.plays(isShown: isShown, moves: moves),
            "items": items,
            "selection": selection as Any,
            "close": close,
            "bodyTime": bodyTime,
            "size": size,
            "cardName": (room == nil || namesCard ? card.name : nil) as Any,
            "answers": answers,
            "inset": SpotTokens.padding,
            "corner": corner,
            "isOnSolid": isOnSolid,
            "ink": SpotTheme.ink(onSolid: isOnSolid).color,
            "secondary": SpotTheme.secondary.amount(isDark: scheme == .dark),
            "accent": SpotTheme.accent.color,
            "title": SpotType.title,
            "detail": SpotType.detail,
            "metric": SpotType.metric,
            "value": SpotType.value,
            "tip": tipView,
            "media": mediaView,
            "columnGap": SpotTokens.columnGap,
            "rowGap": SpotTokens.rowGap,
            "columns": SpotTokens.windowColumns,
            "tipDelay": SpotTipView.delay,
            "theme": theme
        ]
    }

    private var theme: [String: Any] {
        SpotLoadedTheme.shared.viewTheme(isDark: scheme == .dark, corner: room == nil ? corner : surface.radius)
    }

    @ViewBuilder
    private var content: some View {
        switch views.phase(of: source) {
        case .building:
            Color.clear
        case .ready(let make) where isShown || views.isKept(source):
            make(values, input, isHeld ? { _ in } : send ?? { _ in })
        case .ready:
            Color.clear
        case .failed(let reason):
            Text(reason)
                .font(SpotType.detail)
                .minimumScaleFactor(SpotType.leastViewScale)
                .foregroundStyle(SpotTheme.ink.opacity(SpotTheme.secondary))
                .padding(SpotTokens.padding)
        }
    }
}
