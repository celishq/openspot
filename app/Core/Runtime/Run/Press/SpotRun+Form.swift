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
        return try await firstAnswer(to: message, key: key)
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
        return try await firstAnswer(to: message, key: key)
    }

    private struct Submission {
        let message: Message
        let key: String
        let pipe: CallPipe?
    }

    private func submission(of draft: FormDraft, to action: CommandAction, item: SpotItem?) -> Submission? {
        let word: String? = if case .word(let name) = action.kind, draft.form.action == nil { name } else { nil }
        let call = draft.form.action ?? (word == nil ? action.callName : ScriptEntry.command.name)
        guard let key = freeKey(call, item: word == nil ? item?.run : nil, pastAnswered: true) else { return nil }
        let message = word.map { ScriptEntry.command.message([$0], then: draft.inputs) }
            ?? Message(call, inputs: draft.inputs + (item.map { [TextBlock.Field(key: Self.itemInput, value: $0.run)] } ?? []) + action.carriedRows)
        let pipe = subjectPipe.flatMap { word == nil && $0.action == call ? $0.pipe : nil }
        if pipe != nil { subjectPipe = nil }
        return Submission(message: message, key: key, pipe: pipe)
    }

    func submitClosing(_ action: CommandAction, item: SpotItem?, draft: FormDraft) {
        guard let sent = submission(of: draft, to: action, item: item) else { return }
        act(sent.message, key: sent.key, as: Act(ended: sent.pipe?.ended, press: Press(after: .close, wait: draft.form.wait)), pipe: sent.pipe)
    }

    public func submit(_ action: CommandAction, item: SpotItem?, draft: FormDraft) async throws -> CallAnswer {
        guard let sent = submission(of: draft, to: action, item: item) else { return .stopped }
        guard !scriptMode.keepsState else {
            act(sent.message, key: sent.key, as: Act(ended: sent.pipe?.ended), pipe: sent.pipe)
            return .done
        }
        guard let output = try await answer(to: sent.message, key: sent.key, pipe: sent.pipe) else { return .stopped }
        sent.pipe?.ended?(.ended)
        if let form = Self.form(in: output) {
            if draft.isMultiple { show(need: .change) }
            return .form(form)
        }
        show(selecting: output.select, need: .change)
        return .done
    }

    private func firstAnswer(to message: Message, key: String) async throws -> CallAnswer {
        try await withCheckedThrowingContinuation { waiting in
            send(message, key: key) { waiting.resume(with: $0) }
        }
    }

    func send(_ message: Message, key: String, untilDone: Bool = false, then answered: @escaping (Result<CallAnswer, Error>) -> Void) {
        let first = FirstFrame(takesOnlyForm: untilDone, answered)
        if !send(Call(message: message, key: key, purpose: .act(Act(first: first, started: runs.clock.now())))) { first.end(.stopped) }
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
