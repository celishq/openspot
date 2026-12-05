public enum ItemKey: String, CaseIterable, Sendable {
    case action, title, detail, icon, badge, tone, value, keywords, pin, hides, file, close, shake
    case openTitle = "open.title"
    case wait
    case route
    case routeTitle = "route.title"
    case routeReplace = "route.replace"
    case routeQuery = "route.query"
    case session
    case query
}
