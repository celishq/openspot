import Foundation

public struct KeyMeaning: Identifiable, Sendable {
    let key: ActionKey
    let act: String
    public let title: String?

    public var id: String {
        key.text
    }

    public var label: String {
        key.label
    }

    static let kept: [KeyMeaning] = [
        ("return", "the main act", nil), ("tab", "Hand to a spot", nil), ("escape", "Back", nil),
        ("cmd+k", "Actions", "Open the menu of actions"), ("cmd+return", "Paste", "Paste into the app in front"),
        ("cmd+,", "Settings", "Open a spot’s settings"), ("cmd+y", "Timeline", "Open a spot’s timeline"), ("cmd+shift+y", "Timeline", nil),
        ("cmd+p", "Peek", "Peek at an item"), ("cmd+w", "Close", "Close the panel"),
    ].compactMap { text, act, title in ActionKey(text: text).map { KeyMeaning(key: $0, act: act, title: title) } } + [
        KeyMeaning(key: ActionKey(name: "[", isCommand: true), act: "Back", title: "Go back"),
        KeyMeaning(key: ActionKey(name: "]", isCommand: true), act: "Forward", title: "Go forward")
    ]

    public static let listed = kept.filter { $0.title != nil }

    static func act(keeping key: ActionKey, from title: String?) -> String? {
        guard let kept = kept.first(where: { $0.key == key }), kept.act != title else { return nil }
        return kept.act
    }

    static func refusal(of text: String, for spot: String) -> String? {
        guard let key = ActionKey(text: text), key.isCommand else { return "In the panel, hold ⌘ with a letter or a digit" }
        if listed.contains(where: { $0.key == key }) || SpotsModel.editsText(key) { return "\(key.label) already works in the panel" }
        return act(keeping: key, from: spot).map { "\(key.label) is for \($0)" }
    }
}
