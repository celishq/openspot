import CoreGraphics
import Foundation

extension ViewTree {
    private static let letterShare: CGFloat = 0.5
    private static let headingLetterShare: CGFloat = 0.6

    public func height(in width: CGFloat, variants: Set<Style.Variant> = [.sheet], known: KnownSizes = .none, adding foot: [String] = []) -> CGFloat? {
        let shown = Set(shown(in: variants, adding: foot))
        let root = style.resolved(for: variants)
        let fills = shown.contains { id in
            guard let node = nodes[id] else { return false }
            let holder = node.parent.flatMap { nodes[$0] }?.style.resolved(for: variants) ?? root
            let style = node.style.resolved(for: variants)
            if node.kind == .items { return known.list == nil }
            return style.grows == true && ((holder.arrangement ?? .column) == .column || style.isAbsolute)
        }
        guard !fills else { return nil }
        return measure(children + foot, style: root, in: variants, shown: shown, known: known, width: width).height
    }

    func frames(in width: CGFloat, room: CGFloat, known: KnownSizes) -> [String: CGRect] {
        let variants: Set<Style.Variant> = [.sheet]
        let shown = Set(shown(in: variants))
        let root = style.resolved(for: variants)
        let height = height(in: width) ?? max(measure(children, style: root, in: variants, shown: shown, known: known, width: width).height, room)
        var frames: [String: CGRect] = [:]
        lay(children, style: root, in: variants, shown: shown, known: known, size: CGSize(width: width, height: height), into: &frames)
        return frames
    }

    private func lay(_ ids: [String], style: Style, in variants: Set<Style.Variant>, shown: Set<String>, known: KnownSizes, size: CGSize, into frames: inout [String: CGRect]) {
        let placed = ids.filter(shown.contains).compactMap { nodes[$0] }
        let children = placed.map { node in
            BoxLayout.Child(style: node.style.resolved(for: variants)) { width, _ in measure(node, in: variants, shown: shown, known: known, width: width) }
        }
        let room = CGSize(width: size.width - style.insets.width, height: size.height - style.insets.height)
        let layout = BoxLayout(style: style).place(children, width: room.width, height: room.height)
        for (node, frame) in zip(placed, layout.frames) {
            frames[node.id] = frame
            guard node.kind != .items, node.kind == .box || !node.children.isEmpty else { continue }
            lay(node.children, style: node.style.resolved(for: variants), in: variants, shown: shown, known: known, size: frame.size, into: &frames)
        }
    }

    private func measure(_ ids: [String], style: Style, in variants: Set<Style.Variant>, shown: Set<String>, known: KnownSizes, width: CGFloat?) -> CGSize {
        let insets = style.insets
        let children = ids.filter(shown.contains).compactMap { nodes[$0] }.map { node in
            BoxLayout.Child(style: node.style.resolved(for: variants)) { width, _ in measure(node, in: variants, shown: shown, known: known, width: width) }
        }
        let size = BoxLayout(style: style).place(children, width: width.map { $0 - insets.width }, height: nil).size
        return CGSize(width: size.width + insets.width, height: size.height + insets.height)
    }

    private func measure(_ node: ViewNode, in variants: Set<Style.Variant>, shown: Set<String>, known: KnownSizes, width: CGFloat?) -> CGSize {
        let style = node.style.resolved(for: variants)
        if node.kind == .items, let list = known.list {
            return CGSize(width: width ?? 0, height: list + style.insets.height)
        }
        if node.kind != .items, node.kind == .box || !node.children.isEmpty {
            return measure(node.children, style: style, in: variants, shown: shown, known: known, width: width)
        }
        return CGSize(width: width ?? (known.words[node.id] ?? 0) + style.insets.width, height: leafHeight(node, style, width: width))
    }

    func leafHeight(_ node: ViewNode, _ style: Style, width: CGFloat?) -> CGFloat {
        let room = width.map { max($0 - style.insets.width, 0) }
        let content = BlockKind.wordsKinds.contains(node.kind) ? textHeight(node, style, width: room) : node.naturalSize.height
        return content + style.insets.height
    }

    private func textHeight(_ node: ViewNode, _ style: Style, width: CGFloat?) -> CGFloat {
        let type = SpotTokens.layout.type
        let face: Double? = switch style.font {
        case .title, .section: type.title
        case .detail: type.detail
        case .heading: SpotTokens.headingFace
        case .lead: SpotTokens.leadFace
        case .display: SpotTokens.displayFace
        case .metric, .value: nil
        case nil: type.body
        }
        guard let face else { return SpotTokens.listRow }
        let room = width.map { node.icon?.symbol == nil ? $0 : $0 - SpotTokens.listIconSize - SpotTokens.partLineGap }
        let limit = style.truncates ? 1 : style.lineLimit
        let font = style.font
        let measure = font == nil || node.markdown != nil || font == .heading || font == .lead ? TextWidth.measure : nil
        let share = font == .heading ? Self.headingLetterShare : Self.letterShare
        let width: (Substring) -> CGFloat = { word in measure?(String(word), font) ?? CGFloat(word.count) * CGFloat(face) * share }
        if let blocks = node.markdown {
            return MarkdownBlock.height(of: blocks, in: room) { measure?(String($0), nil) ?? CGFloat($0.count) * CGFloat(type.body) * Self.letterShare }
        }
        let titleLines = (node.title ?? node.value).map { Self.lines(of: $0, width: width, room: room, limit: limit) } ?? 1
        let leading: CGFloat = switch style.font {
        case .heading: SpotTokens.headingLeading
        case .lead: SpotTokens.leadLeading
        default: SpotTokens.textLeading
        }
        let title = CGFloat(titleLines) * (CGFloat(face) + leading)
        guard let detail = node.detail else { return title }
        let detailLines = Self.lines(of: detail, width: { CGFloat($0.count) * CGFloat(type.detail) * Self.letterShare }, room: room, limit: limit)
        return title + SpotTokens.textLineGap + CGFloat(detailLines) * (CGFloat(type.detail) + SpotTokens.textLeading)
    }

    static func lines(ofDetail text: String, in room: CGFloat) -> Int {
        lines(of: text, width: { TextWidth.measure?(String($0), .detail) ?? CGFloat($0.count) * CGFloat(SpotTokens.layout.type.detail) * letterShare }, room: room, limit: nil)
    }

    static func lines(of text: String, width measure: (Substring) -> CGFloat, room: CGFloat?, limit: Int?) -> Int {
        guard let room, room > 0 else { return 1 }
        let letter = measure(" ")
        var count = 0
        for paragraph in text.split(separator: "\n", omittingEmptySubsequences: false) {
            var used: CGFloat = 0
            count += 1
            for word in paragraph.split(separator: " ") {
                let width = measure(word)
                if used > 0, used + letter + width > room {
                    count += 1
                    used = 0
                }
                if used == 0, width > room {
                    count += Int((width / room).rounded(.up)) - 1
                    used = width.truncatingRemainder(dividingBy: room)
                } else {
                    used += (used > 0 ? letter : 0) + width
                }
            }
        }
        return min(max(count, 1), limit ?? .max)
    }
}
