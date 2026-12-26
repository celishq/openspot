import Foundation

extension Spot {
    public var pressableCommands: [Manifest.Action] {
        self.commands.filter { !$0.lacksInput }
    }

    var shortcutKeys: [SpotRows.Key] {
        let icon = picture
        let commands = pressableCommands.filter { !$0.changes }.map { action in
            SpotRows.Key(act: .command(action.id), title: action.title ?? "", icon: action.icon ?? icon, isChangeable: isChangeable(action.id), takesTurns: action.takesTurns)
        }
        let float = self.floats ? [SpotRows.Key(act: .float, title: self.floatsAtTextCursor ? "Open at the text cursor" : "Open at the pointer", icon: "rectangle.on.rectangle")] : []
        return [SpotRows.Key(act: .open, title: "Open", icon: icon)] + commands + float
    }
}
