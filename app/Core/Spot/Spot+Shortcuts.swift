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
        let float = offers(.float) ? [SpotRows.Key(act: .float, title: self.floatsAtTextCursor ? "Float at the text cursor" : SpotPlace.float.title, icon: SpotPlace.float.icon)] : []
        return [SpotRows.Key(act: .open, title: "Open", icon: icon)] + commands + float
    }
}
