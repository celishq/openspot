struct FocusLines: Equatable, Sendable {
    enum Stop: Equatable {
        case part(String)
        case rows
    }

    private struct Row: Equatable {
        let box: String
        var line = 0
    }

    private var lines: [[String]] = []
    private var rowsLine = 0

    init() {}

    init(of tree: ViewTree, parts: Set<String>, in variants: Set<Style.Variant>, adding foot: [String] = []) {
        let shown = Set(tree.shown(in: variants, adding: foot))
        var last: Row?
        func walk(_ ids: [String], row: (String) -> Row?) {
            for id in ids {
                guard let node = tree.node(id) else { continue }
                if node.kind == .items {
                    rowsLine = lines.count
                    last = nil
                    continue
                }
                let row = row(id)
                if parts.contains(id), node.part?.isFocusable == true {
                    if let row, row == last, !lines.isEmpty {
                        lines[lines.count - 1].append(id)
                    } else {
                        lines.append([id])
                        last = row
                    }
                }
                let style = node.style.resolved(for: variants)
                switch style.arrangement {
                case .row:
                    walk(node.children) { _ in Row(box: id) }
                case .grid:
                    let cells = Self.cells(of: node, style, in: tree, shown: shown, variants: variants)
                    walk(node.children) { cells[$0].map { Row(box: id, line: $0) } ?? row }
                default:
                    walk(node.children) { _ in row }
                }
            }
        }
        walk(tree.children + foot) { _ in nil }
    }

    private static func cells(of box: ViewNode, _ grid: Style, in tree: ViewTree, shown: Set<String>, variants: Set<Style.Variant>) -> [String: Int] {
        let children = box.children.filter(shown.contains).compactMap(tree.node).map { (id: $0.id, style: $0.style.resolved(for: variants)) }.filter { !$0.style.isAbsolute }
        return Dictionary(uniqueKeysWithValues: zip(children.map(\.id), BoxLayout.rows(of: children.map(\.style), in: grid)))
    }

    var isEmpty: Bool {
        lines.isEmpty
    }

    var order: [String] {
        Array(lines.joined())
    }

    func contains(_ id: String) -> Bool {
        lines.contains { $0.contains(id) }
    }

    func along(from id: String, by step: Int, toEdge: Bool) -> String? {
        guard let line = lines.first(where: { $0.contains(id) }), let index = line.firstIndex(of: id) else { return nil }
        return line[min(max(index + step * (toEdge ? line.count : 1), 0), line.count - 1)]
    }

    func across(from id: String, by step: Int, stopsAtRows: Bool) -> Stop? {
        guard let index = lines.firstIndex(where: { $0.contains(id) }) else { return nil }
        if stopsAtRows, (index < rowsLine) != (index + step < rowsLine) { return .rows }
        let target = min(max(index + step, 0), lines.count - 1)
        guard target != index else { return nil }
        let column = lines[index].firstIndex(of: id) ?? 0
        return .part(lines[target][min(column, lines[target].count - 1)])
    }

    func besideRows(above: Bool) -> String? {
        let target = above ? rowsLine - 1 : rowsLine
        return lines.indices.contains(target) ? lines[target].first : nil
    }
}
