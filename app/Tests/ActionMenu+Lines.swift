@testable import OpenspotCore

extension ActionMenu {
    var titles: [String] {
        lines.compactMap { if case .title(let title, _) = $0 { title } else { nil } }
    }

    var dividers: [Int] {
        lines.compactMap { if case .divider(let index) = $0 { index } else { nil } }
    }

    var miss: String? {
        if case .miss(let text)? = lines.last { text } else { nil }
    }
}
