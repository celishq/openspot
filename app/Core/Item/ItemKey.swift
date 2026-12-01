public enum ItemKey: String, CaseIterable, Sendable {
    case title, detail, icon, badge, tone, value, place, keywords, pin, hides, file, close, shake
    case openTitle = "open.title"
    case openWait = "open.wait"
    case route
    case routeTitle = "route.title"
    case routeReplace = "route.replace"
    case routeQuery = "route.query"
    case session
    case query
}
