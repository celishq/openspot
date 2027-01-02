import Foundation

public enum MenuField: Equatable, Sendable {
    case search(String)
    case number(of: ActionMenu.Row, text: String)

    var text: String {
        switch self {
        case .search(let text), .number(_, let text): text
        }
    }

    var isNumber: Bool {
        if case .number = self { true } else { false }
    }

    var prompt: String {
        switch self {
        case .search: "Search actions"
        case .number(let row, _): row.name
        }
    }

    var miss: String? {
        switch self {
        case .search(let text):
            return text.isEmpty ? nil : "No action matches “\(text)”"
        case .number(let row, let text):
            let typed = text.trimmingCharacters(in: .whitespaces)
            return typed.isEmpty ? "Type a number" : "\(row.name) doesn't take “\(typed)”"
        }
    }

    func holding(_ text: String) -> MenuField {
        switch self {
        case .search: .search(text)
        case .number(let row, _): .number(of: row, text: text)
        }
    }
}
