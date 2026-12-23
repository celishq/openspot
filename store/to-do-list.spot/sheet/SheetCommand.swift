/// What a key does to a whole sheet. The menu of the sheet shows each one, and its window answers the key.
enum SheetCommand: Hashable {
    case add, nextLook, paint(SheetColor)

    static func all(in look: Look) -> [SheetCommand] { [.add, .nextLook] + look.colors.map(SheetCommand.paint) }

    var title: String {
        switch self {
        case .add: "New Sheet"
        case .nextLook: "Next Look"
        case .paint(let color): color.name
        }
    }

    /// Its key, pressed with ⌘. A color has the number of its place in the look.
    func key(in look: Look) -> Character {
        switch self {
        case .add: "n"
        case .nextLook: "l"
        case .paint(let color): Character("\((look.colors.firstIndex(of: color) ?? 0) + 1)")
        }
    }

    @MainActor func run(on state: SheetState) {
        switch self {
        case .add: state.tell(.add)
        case .nextLook: state.wear(state.look.next)
        case .paint(let color): state.paint(color)
        }
    }
}
