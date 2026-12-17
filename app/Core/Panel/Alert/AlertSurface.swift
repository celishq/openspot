@MainActor
protocol AlertSurface: AnyObject {
    func turnAlerts(_ turn: () -> Void)
    func alertEnded(_ id: PanelAlert.ID)
}
