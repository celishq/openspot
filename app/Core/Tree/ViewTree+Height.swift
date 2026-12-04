import CoreGraphics
import Foundation

extension ViewTree {
    private static let letterShare: CGFloat = 0.5

    public func height(in width: CGFloat, variants: Set<Style.Variant> = [.sheet]) -> CGFloat? {
        let shown = Set(shown(in: variants))
        let root = style.resolved(for: variants)
        let fills = shown.contains { id in
            guard let node = nodes[id] else { return false }
            let holder = node.parent.flatMap { nodes[$0] }?.style.resolved(for: variants) ?? root
            let style = node.style.resolved(for: variants)
            return node.kind == .items || style.grows == true && ((holder.arrangement ?? .column) == .column || style.isAbsolute)
        }
        guard !fills else { return nil }
        return measure(children, style: root, in: variants, shown: shown, words: [:], width: width).height
    }

    func frames(in width: CGFloat, room: CGFloat, words: [String: CGFloat]) -> [String: CGRect] {
        let variants: Set<Style.Variant> = [.sheet]
        let shown = Set(shown(in: variants))
        let root = style.resolved(for: variants)
        let height = height(in: width) ?? max(measure(children, style: root, in: variants, shown: shown, words: words, width: width).height, room)
        var frames: [String: CGRect] = [:]
        lay(children, style: root, in: variants, shown: shown, words: words, size: CGSize(width: width, height: height), into: &frames)
        return frames
    }

    private func lay(_ ids: [String], style: Style, in variants: Set<Style.Variant>, shown: Set<String>, words: [String: CGFloat], size: CGSize, into frames: inout [String: CGRect]) {
        let placed = ids.filter(shown.contains).compactMap { nodes[$0] }
        let children = placed.map { node in
            BoxLayout.Child(style: node.style.resolved(for: variants)) { width, _ in measure(node, in: variants, shown: shown, words: words, width: width) }
        }
        let room = CGSize(width: size.width - style.insets.width, height: size.height - style.insets.height)
        let layout = BoxLayout(style: style).place(children, width: room.width, height: room.height)
        for (node, frame) in zip(placed, layout.frames) {
            frames[node.id] = frame
            guard node.kind != .items, node.kind == .box || !node.children.isEmpty else { continue }
            lay(node.children, style: node.style.resolved(for: variants), in: variants, shown: shown, words: words, size: frame.size, into: &frames)
        }
    }

    private func measure(_ ids: [String], style: Style, in variants: Set<Style.Variant>, shown: Set<String>, words: [String: CGFloat], width: CGFloat?) -> CGSize {
        let insets = style.insets
        let children = ids.filter(shown.contains).compactMap { nodes[$0] }.map { node in
            BoxLayout.Child(style: node.style.resolved(for: variants)) { width, _ in measure(node, in: variants, shown: shown, words: words, width: width) }
        }
        let size = BoxLayout(style: style).place(children, width: width.map { $0 - insets.width }, height: nil).size
        return CGSize(width: size.width + insets.width, height: size.height + insets.height)
    }

    private func measure(_ node: ViewNode, in variants: Set<Style.Variant>, shown: Set<String>, words: [String: CGFloat], width: CGFloat?) -> CGSize {
        let style = node.style.resolved(for: variants)
        if node.kind != .items, node.kind == .box || !node.children.isEmpty {
            return measure(node.children, style: style, in: variants, shown: shown, words: words, width: width)
        }
        return CGSize(width: width ?? (words[node.id] ?? 0) + style.insets.width, height: leafHeight(node, style, width: width))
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
        case .metric, .value: nil
        case nil: type.body
        }
        guard let face else { return SpotTokens.listRow }
        let room = width.map { node.icon?.symbol == nil ? $0 : $0 - SpotTokens.listIconSize - SpotTokens.partLineGap }
        let limit = style.truncates ? 1 : style.lineLimit
        let isHeading = style.font == .heading
        let width: (Character) -> CGFloat = { isHeading ? Self.headingShare(of: $0) : Self.letterShare }
        let titleLines = (node.title ?? node.value).map { Self.lines(of: $0, face: face, share: width, room: room, limit: limit) } ?? 1
        let leading: CGFloat = switch style.font {
        case .heading: SpotTokens.headingLeading
        case .lead: SpotTokens.leadLeading
        default: SpotTokens.textLeading
        }
        let title = CGFloat(titleLines) * (CGFloat(face) + leading)
        guard let detail = node.detail else { return title }
        let detailLines = Self.lines(of: detail, face: type.detail, share: { _ in Self.letterShare }, room: room, limit: limit)
        return title + SpotTokens.textLineGap + CGFloat(detailLines) * (CGFloat(type.detail) + SpotTokens.textLeading)
    }

    private static let headingWidths: [Character: CGFloat] = [
        "a": 55, "b": 60, "c": 54, "d": 60, "e": 55, "f": 36, "g": 59, "h": 58, "i": 24, "j": 24, "k": 54, "l": 24, "m": 86, "n": 58, "o": 57, "p": 59, "q": 59, "r": 36, "s": 51, "t": 36, "u": 58, "v": 53, "w": 79, "x": 53, "y": 54, "z": 51, "A": 69, "B": 64, "C": 71, "D": 70, "E": 57, "F": 55, "G": 73, "H": 73, "I": 26, "J": 56, "K": 65, "L": 54, "M": 86, "N": 71, "O": 75, "P": 62, "Q": 75, "R": 64, "S": 63, "T": 60, "U": 71, "V": 68, "W": 97, "X": 69, "Y": 67, "Z": 63, "0": 66, "1": 48, "2": 60, "3": 63, "4": 65, "5": 63, "6": 65, "7": 57, "8": 65, "9": 65,
        " ": 20, ".": 24, ",": 24, "'": 27, "’": 24, "-": 44, "&": 70, "›": 41
    ]

    private static func headingShare(of letter: Character) -> CGFloat {
        (headingWidths[letter] ?? 60) / 97
    }

    private static func lines(of text: String, face: Double, share: (Character) -> CGFloat, room: CGFloat?, limit: Int?) -> Int {
        guard let room, room > 0 else { return 1 }
        let letter = CGFloat(face) * share(" ")
        var count = 0
        for paragraph in text.split(separator: "\n", omittingEmptySubsequences: false) {
            var used: CGFloat = 0
            count += 1
            for word in paragraph.split(separator: " ") {
                let width = word.reduce(0) { $0 + CGFloat(face) * share($1) }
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
