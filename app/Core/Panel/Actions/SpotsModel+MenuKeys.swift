import Foundation

extension SpotsModel {
    var chipMenuRows: [KeyRow] {
        [
            KeyRow("tab", shift: nil, does: { [self] key in turnAttachment(by: key.isShift ? -1 : 1) }),
            KeyRow(",", command: true) { [self] _ in
                guard let source = attachments.selectedChip?.spot else { return nil }
                leaveMenu()
                return openSettings(at: .spotOf(source)) || true
            },
        ]
    }

    var menuRows: [KeyRow] {
        let close: @MainActor (ActionKey) -> Bool? = { [self] _ in
            leaveMenu()
            return true
        }
        let clearOrClose: @MainActor (ActionKey) -> Bool? = { [self] key in
            guard menu?.query.isEmpty == false else { return close(key) }
            searchMenu("")
            return true
        }
        let move = { [self] (step: Int) -> @MainActor (ActionKey) -> Void in
            { [self] key in menu?.move(by: step, toEdge: key.isCommand) }
        }
        return (isChipMenu ? chipMenuRows : []) + [
            KeyRow("k", command: true, act: close),
            KeyRow("escape", act: clearOrClose),
            KeyRow("up", command: nil, does: move(-1)),
            KeyRow("down", command: nil, does: move(1)),
            KeyRow("return", does: { [self] _ in
                putFirst()
                pressMenu()
            }),
            KeyRow("right") { [self] _ in
                guard menu?.selectedRow?.children.isEmpty == false else { return nil }
                _ = menu?.enterSelected()
                return true
            },
            KeyRow("left") { [self] _ in
                guard menu?.parent != nil else { return nil }
                _ = menu?.back()
                return true
            },
            .any { [self] key in
                let types = menu?.isSearchable == true && !key.isCommand
                guard !types, let action = menu?.rows.compactMap(\.action).first(where: { $0.key == key }) else { return !types }
                menu?.select(action)
                pressMenu()
                return true
            },
        ]
    }
}
