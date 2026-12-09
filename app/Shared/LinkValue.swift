enum LinkValue {
    static let variable = "OPENSPOT_LINK"
    static let separator = "@"

    static func token(of link: String) -> String {
        String(link.prefix { String($0) != separator })
    }

    static func place(of link: String) -> String? {
        guard let cut = link.firstIndex(where: { String($0) == separator }) else { return nil }
        return String(link[link.index(after: cut)...])
    }
}
