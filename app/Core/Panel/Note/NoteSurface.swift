@MainActor
protocol NoteSurface: AnyObject {
    func turnNotes(_ turn: () -> Void)
    func noteEnded(_ id: PanelNote.ID)
}
