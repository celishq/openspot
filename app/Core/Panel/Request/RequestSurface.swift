@MainActor
protocol RequestSurface: AnyObject {
    func turnRequests(_ turn: () -> Void)
    func requestEnded(_ id: PanelRequest.ID)
}
