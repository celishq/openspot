public enum ChoiceChange: String, Sendable {
    case add
    case remove

    public func word(of choice: String) -> String {
        "\(choice).\(rawValue)"
    }
}
