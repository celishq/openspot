import Foundation

struct KeyMeaning: Sendable {
    let key: ActionKey
    let act: String

    static let kept: [KeyMeaning] = [
        ("return", "the main act"), ("tab", "Hand to a spot"), ("escape", "Back"),
        ("cmd+return", "Paste"), ("cmd+,", "Settings"), ("cmd+k", "Actions"), ("cmd+y", "Timeline"), ("cmd+shift+y", "Timeline"),
        ("cmd+p", "Peek"), ("cmd+w", "Close"), ("cmd+[", "Back"), ("cmd+]", "Forward"),
    ].compactMap { text, act in ActionKey(text: text).map { KeyMeaning(key: $0, act: act) } }

    static func fault(of key: ActionKey, title: String?) -> String? {
        guard let kept = kept.first(where: { $0.key == key }), kept.act != title else { return nil }
        return "takes \(key.label), which Openspot keeps for \(kept.act). Pick another key."
    }
}
