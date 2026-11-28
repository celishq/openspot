import Foundation

public enum SearchPrompt {
    public static let verb = "Search"
    public static let grid = "spots"
    public static let actions = "actions"

    public static func word(placeholder: String) -> String {
        let lead = verb + " "
        return placeholder.hasPrefix(lead) ? String(placeholder.dropFirst(lead.count)) : placeholder
    }

    public static func word(for title: String) -> String {
        title.split(separator: " ", omittingEmptySubsequences: false).map { word in
            word.dropFirst().contains(where: \.isUppercase) ? String(word) : word.lowercased()
        }.joined(separator: " ")
    }
}
