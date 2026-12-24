public enum CardCondition: String, CaseIterable, Sendable {
    case offPanel = "off-panel"
    case onPanel = "on-panel"
    case offDesktop = "off-desktop"
    case onDesktop = "on-desktop"
    case inFront = "in-front"
    case behind
    case running
}
