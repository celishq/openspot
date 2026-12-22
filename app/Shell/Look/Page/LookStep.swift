struct LookStep: Identifiable {
    let title: String
    let go: () -> Void

    var id: String {
        title
    }
}
