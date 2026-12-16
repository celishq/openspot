struct SpotActions: Equatable, Sendable {
    let spot: String
    let actions: [KeptAction]
    let keys: [GlobalKey]
}
