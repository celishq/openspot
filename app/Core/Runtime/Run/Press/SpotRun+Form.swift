import Foundation

extension SpotRun {
    public func change(setting name: String) async throws -> CallAnswer {
        let message = ScriptEntry.settingChange.message([name])
        guard let key = freeKey(EventName.settingChange, item: name), let output = try await answer(to: message, key: key) else { return .stopped }
        if let form = Self.form(in: output) { return .form(form) }
        show(need: .change)
        return .done
    }

    func change(action: CommandAction, item: SpotItem?) async throws -> CallAnswer {
        var message = acting(action, item: item)
        if let value = item.flatMap({ try? spot.action($0.run) })?.value { message.inputs.append(.init(key: Self.valueInput, value: value)) }
        guard let key = freeKey(message.handler, item: item?.run) else { return .stopped }
        return try await withCheckedThrowingContinuation { waiting in
            let first = FirstFrame { waiting.resume(with: $0) }
            if !send(Call(message: message, key: key, purpose: .act(Act(first: first, started: runs.clock.now())))) { first.end(.stopped) }
        }
    }

    public func launch(_ action: CommandAction, search: SearchQuery, onCard: Bool = false) async throws -> CallAnswer {
        let call = action.callName
        guard let key = freeKey(call, onCard: onCard) else { return .stopped }
        expireAnswer()
        let typed = try? spot.action(action.callName)
        let word: String? = if case .word(let name) = action.kind { name } else { nil }
        var message = word.map { ScriptEntry.command.message([$0], [search.text]) }
            ?? typed?.textInput.map { Message(call, inputs: [.init(key: $0.name, value: search.text)]) }
            ?? Message(call)
        message.inputs += action.carried
        return try await withCheckedThrowingContinuation { waiting in
            let first = FirstFrame { waiting.resume(with: $0) }
            if !send(Call(message: message, key: key, purpose: .act(Act(first: first, started: runs.clock.now())))) { first.end(.stopped) }
        }
    }

    func submitClosing(_ action: CommandAction, item: SpotItem?, draft: FormDraft) {
        let call = draft.form.action ?? action.callName
        guard let key = freeKey(call, item: item?.run, pastAnswered: true) else { return }
        let inputs = draft.inputs + (item.map { [TextBlock.Field(key: Self.itemInput, value: $0.run)] } ?? [])
        let pipe = subjectPipe.flatMap { $0.action == call ? $0.pipe : nil }
        if pipe != nil { subjectPipe = nil }
        act(Message(call, inputs: inputs), key: key, as: Act(ended: pipe?.ended, press: Press(after: .close, wait: draft.form.wait)), pipe: pipe)
    }

    public func launch(_ item: SpotItem) async throws -> CallAnswer {
        let message = picking(item)
        guard let key = freeKey(message.handler, item: item.run) else { return .stopped }
        expireAnswer()
        return try await withCheckedThrowingContinuation { waiting in
            let first = FirstFrame { waiting.resume(with: $0) }
            if !send(Call(message: message, key: key, purpose: .act(Act(first: first, started: runs.clock.now())))) { first.end(.stopped) }
        }
    }

    public func submit(_ action: CommandAction, item: SpotItem?, draft: FormDraft) async throws -> CallAnswer {
        let word: String? = if case .word(let name) = action.kind, draft.form.action == nil { name } else { nil }
        let call = draft.form.action ?? (word == nil ? action.callName : ScriptEntry.command.name)
        guard let key = freeKey(call, item: word == nil ? item?.run : nil, pastAnswered: true) else { return .stopped }
        let message = word.map { ScriptEntry.command.message([$0], then: draft.inputs) }
            ?? Message(call, inputs: draft.inputs + (item.map { [TextBlock.Field(key: Self.itemInput, value: $0.run)] } ?? []))
        let pipe = subjectPipe.flatMap { word == nil && $0.action == call ? $0.pipe : nil }
        if pipe != nil { subjectPipe = nil }
        guard !scriptMode.keepsState else {
            act(message, key: key, as: Act(ended: pipe?.ended), pipe: pipe)
            return .done
        }
        guard let output = try await answer(to: message, key: key, pipe: pipe) else { return .stopped }
        pipe?.ended?(.ended)
        if let form = Self.form(in: output) {
            if draft.isMultiple { show(need: .change) }
            return .form(form)
        }
        show(selecting: output.select, need: .change)
        return .done
    }

    func freeKey(_ call: String, item: String? = nil, onCard: Bool = false, pastAnswered: Bool = false) -> String? {
        let key = onCard ? Self.cardKey : Self.key(call: call, item: item)
        guard let running = calls.first(where: { $0.key == key && !(pastAnswered && $0.heard > 0) }) else { return key }
        stopPressed(running)
        return nil
    }

    static func form(in output: Frame) -> ItemForm? {
        ItemForm(output: output).flatMap { $0.fields.isEmpty ? nil : $0 }
    }

    public func call(_ action: String, inputs: [TextBlock.Field] = []) async throws -> [TextBlock.Field] {
        try await frame(of: action, inputs: inputs)?.outputs ?? []
    }

    func frame(of action: String, inputs: [TextBlock.Field] = []) async throws -> Frame? {
        try await answer(to: Message(action, inputs: inputs), key: "call:\(action)", isPressed: false)
    }
}
