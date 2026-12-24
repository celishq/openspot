import Foundation

extension Spot {
    public var mainAct: MainAct {
        switch kind {
        case .toggle: .toggle
        case .slider: MainAct.none
        case .launch, .list: mainCommand.map(MainAct.command) ?? (opensSettings ? .settings : .sheet)
        }
    }

    public var mainCommand: String? {
        guard self.host == nil, let first = pressableCommands.first else { return nil }
        return !self.hasSheet || self.commands.count == 1 && first.after == .close ? first.id : nil
    }

    public var opensSettings: Bool {
        self.host == nil && !self.hasSheet && (self.refusesSheet || !self.commands.isEmpty)
    }

    public var opensOnReturn: Bool {
        mainAct == .sheet
    }

    public var keepsHistory: Bool {
        mainCommand != nil && self.hasSheet
    }

    public func openTitle(hasItem: Bool) -> String? {
        if hasItem { return openTitle ?? "Open" }
        switch mainAct {
        case .toggle: return "Toggle"
        case .command(let command): return self.commands.first { $0.id == command }?.title ?? "Open"
        case .sheet: return "Open"
        case .settings: return "Open Settings"
        case .none: return nil
        }
    }
}
