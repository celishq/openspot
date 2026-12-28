public enum CardCondition: String, CaseIterable, Sendable {
    case offPanel = "off-panel"
    case onPanel = "on-panel"
    case offDesktop = "off-desktop"
    case onDesktop = "on-desktop"
    case desktopFront = "desktop-front"
    case desktopBack = "desktop-back"
    case offFloat = "off-float"
    case overSheet = "over-sheet"
    case running
}
