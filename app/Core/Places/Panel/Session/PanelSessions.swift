struct PanelSessions {
    enum Read: Equatable {
        case idle
        case reading(thenBack: Bool)
    }

    var park = Park()
    var current: Session?
    var window = SessionWindow()
    var read = Read.idle

    mutating func dropBack() {
        if read == .reading(thenBack: true) { read = .reading(thenBack: false) }
    }
}
